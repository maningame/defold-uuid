#!/usr/bin/env bash
# Host tests: builds uuid.cpp for Lua 5.1 and LuaJIT, runs the shared cases, v4 statistics,
# parser fuzzing, also under ASan and UBSan, failures of the random source and a speed check.
#
#   test/host.sh             everything, checks run at the same time
#   test/host.sh asan        one or several checks: lua51 luajit joff asan faults vectors
#
# Needs g++, lua5.1 with headers (liblua5.1-0-dev), libssl-dev (SHA-1 instead of dmCrypt), git,
# python3 3.9+. LuaJIT comes from LUAJIT_DIR (built src/luajit and headers) or is built in $WORK.
# Temporary files go to WORK (/var/tmp/uuid-test by default).

set -e

cd "$(dirname "$0")/.."

WORK=${WORK:-/var/tmp/uuid-test}
COUNT=${COUNT:-1000000}
FUZZ=${FUZZ:-200000}
# v2.1 branch, 2026-11-28; LuaJIT has no release tags
LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
LUA_INCLUDE=/usr/include/lua5.1

build() { # build <dir> <Lua headers> [flags]
  mkdir -p "$WORK/$1"
  g++ -O2 -Wall -Wextra -Werror -fno-exceptions -fPIC -shared -DUUID_HOST -I test -I "$2" "${@:3}" \
    uuid/src/uuid.cpp -o "$WORK/$1/uuid.so" -lcrypto
}

run() { # run <dir with uuid.so> <v4 count> <fuzz iterations> <interpreter...>
  local dir=$1 count=$2 fuzz=$3
  shift 3
  LUA_PATH="./?.lua" LUA_CPATH="$WORK/$dir/?.so" "$@" test/host.lua "$count" "$fuzz"
}

get_luajit() {
  if [ -z "$LUAJIT_DIR" ]; then
    LUAJIT_DIR=$WORK/luajit-$LUAJIT_COMMIT
    if [ ! -x "$LUAJIT_DIR/src/luajit" ]; then
      rm -rf "$LUAJIT_DIR"
      git init -q "$LUAJIT_DIR"
      git -C "$LUAJIT_DIR" fetch -q --depth 1 https://github.com/LuaJIT/LuaJIT.git "$LUAJIT_COMMIT"
      git -C "$LUAJIT_DIR" checkout -q FETCH_HEAD
      make -C "$LUAJIT_DIR" -j8 > /dev/null
    fi
  fi
  LUAJIT=$LUAJIT_DIR/src/luajit
}

check_lua51() {
  build lua51 "$LUA_INCLUDE"
  run lua51 "$COUNT" "$FUZZ" lua5.1
}

check_luajit() {
  build luajit "$LUAJIT_DIR/src"
  run luajit "$COUNT" "$FUZZ" "$LUAJIT"
}

check_joff() {
  build joff "$LUAJIT_DIR/src"
  run joff 100000 "$FUZZ" "$LUAJIT" -joff
}

check_asan() {
  build asan "$LUA_INCLUDE" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -fno-sanitize-recover=all
  LD_PRELOAD="$(g++ -print-file-name=libasan.so) $(g++ -print-file-name=libubsan.so)" \
    ASAN_OPTIONS=detect_leaks=${LEAKS:-1} run asan 100000 "$FUZZ" lua5.1
}

# faults.c replaces open and read, _FORTIFY_SOURCE would call other names
check_faults() {
  build faults "$LUA_INCLUDE" -U_FORTIFY_SOURCE
  gcc -O2 -Wall -Wextra -Werror -U_FORTIFY_SOURCE -fPIC -shared test/faults.c -o "$WORK/faults/faults.so" -ldl
  local getrandom urandom want
  while read -r getrandom urandom want; do
    echo "getrandom $getrandom, /dev/urandom $urandom: $want"
    (ulimit -n 32; FAULT_GETRANDOM=$getrandom FAULT_URANDOM=$urandom LUA_CPATH="$WORK/faults/?.so" \
      LD_PRELOAD="$WORK/faults/faults.so" lua5.1 test/faults.lua "$want")
  done <<< "ok ok getrandom
short ok getrandom
eintr ok getrandom
enosys ok urandom
eperm ok urandom
enosys short urandom
enosys eintr urandom
eio ok error
zero ok error
enosys eacces error
eperm eacces error
enosys eio error
enosys eof error"
}

check_vectors() {
  mkdir -p "$WORK"
  python3 tools/gen_vectors.py > "$WORK/vectors.lua"
  diff -u test/vectors.lua "$WORK/vectors.lua"
  echo "test/vectors.lua matches tools/gen_vectors.py"
}

checks=("$@")
[ $# -gt 0 ] || checks=(lua51 luajit joff asan faults vectors)
mkdir -p "$WORK"
case " ${checks[*]} " in *" luajit "* | *" joff "*) get_luajit ;; esac

pids=()
for name in "${checks[@]}"; do
  declare -F "check_$name" > /dev/null || { echo "unknown check: $name"; exit 2; }
  (set -e; "check_$name") > "$WORK/$name.log" 2>&1 &
  pids+=($!)
done

failed=0
for i in "${!checks[@]}"; do
  status=0
  wait "${pids[$i]}" || status=$?
  echo "== ${checks[$i]}"
  cat "$WORK/${checks[$i]}.log"
  if [ "$status" -ne 0 ]; then
    echo "FAILED: ${checks[$i]}, exit code $status"
    failed=1
  fi
done
[ "$failed" -eq 0 ] || exit 1
echo "all host tests passed"
