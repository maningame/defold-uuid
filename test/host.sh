#!/usr/bin/env bash
# Host tests: builds uuid.cpp for Lua 5.1 and LuaJIT, runs the shared cases, v4 statistics,
# parser fuzzing under ASan and UBSan, and a speed check.
#
#   test/host.sh
#
# Needs g++, lua5.1 with headers (liblua5.1-0-dev), libssl-dev (SHA-1 instead of dmCrypt), git.
# LuaJIT comes from LUAJIT_DIR (built src/luajit and headers) or is built in $WORK.
# Temporary files go to WORK (/var/tmp/uuid-test by default).

set -e

cd "$(dirname "$0")/.."

WORK=${WORK:-/var/tmp/uuid-test}
COUNT=${COUNT:-1000000}
FUZZ=${FUZZ:-200000}
mkdir -p "$WORK"

if [ -z "$LUAJIT_DIR" ]; then
  LUAJIT_DIR=$WORK/luajit
  if [ ! -x "$LUAJIT_DIR/src/luajit" ]; then
    rm -rf "$LUAJIT_DIR"
    git clone -q --depth 1 -b v2.1 https://github.com/LuaJIT/LuaJIT.git "$LUAJIT_DIR"
    make -C "$LUAJIT_DIR" -j8 > /dev/null
  fi
fi
LUAJIT=$LUAJIT_DIR/src/luajit

build() { # build <dir> <Lua headers> [flags]
  mkdir -p "$WORK/$1"
  g++ -O2 -Wall -Wextra -Werror -fno-exceptions -fPIC -shared -DUUID_HOST -I test -I "$2" "${@:3}" \
    uuid/src/uuid.cpp -o "$WORK/$1/uuid.so" -lcrypto
}
build lua51 /usr/include/lua5.1
build luajit "$LUAJIT_DIR/src"
build asan /usr/include/lua5.1 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -fno-sanitize-recover=all

run() { # run <dir with uuid.so> <v4 count> <fuzz iterations> <interpreter...>
  local dir=$1 count=$2 fuzz=$3
  shift 3
  echo "== $*"
  LUA_PATH="./?.lua" LUA_CPATH="$WORK/$dir/?.so" "$@" test/host.lua "$count" "$fuzz"
}
run lua51 "$COUNT" "$FUZZ" lua5.1
run luajit "$COUNT" "$FUZZ" "$LUAJIT"
run luajit 100000 "$FUZZ" "$LUAJIT" -joff

echo "== ASan + UBSan, lua5.1"
asan=$(g++ -print-file-name=libasan.so)
ubsan=$(g++ -print-file-name=libubsan.so)
LD_PRELOAD="$asan $ubsan" ASAN_OPTIONS=detect_leaks=0 run asan 100000 "$FUZZ" lua5.1

echo "all host tests passed"
