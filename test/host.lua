-- Host checks: shared cases, v4 bit statistics, parser fuzzing against a Lua pattern reference
-- and a speed check. Run by test/host.sh.
--   lua host.lua [v4 count for statistics] [fuzz iterations]

local COUNT = tonumber(arg[1]) or 1000000
local FUZZ = tonumber(arg[2]) or 200000

require "uuid"
local cases = require "test.cases"

local failed = 0
local function fail(msg)
	failed = failed + 1
	if failed <= 20 then
		print("FAIL " .. msg)
	end
end

-- 1. Shared cases
local p, f = cases.run(print)
print(string.format("cases: %d passed, %d failed", p, f))
failed = failed + f

-- 2. v4: no repeats, frequency of every bit. A per-byte value histogram is cheaper than
-- splitting bits in Lua 5.1 without the bit library
local seen, dups = {}, 0
local hist = {}
for i = 1, 16 do
	hist[i] = {}
	for v = 0, 255 do
		hist[i][v] = 0
	end
end
for _ = 1, COUNT do
	local id = uuid.v4()
	if seen[id] then
		dups = dups + 1
	end
	seen[id] = true
	local b = { uuid.parse(id):byte(1, 16) }
	for i = 1, 16 do
		local h = hist[i]
		h[b[i]] = h[b[i]] + 1
	end
end
seen = nil
if dups > 0 then
	fail(string.format("v4: %d repeats in %d", dups, COUNT))
end

-- A free bit is 0.5 ± 5σ (σ = 0.5/√n): over 122 bits a false alarm is rarer than once in 10,000 runs
local tolerance = 5 * 0.5 / math.sqrt(COUNT)
local worst = 0
for i = 1, 16 do
	for bit = 0, 7 do
		local ones = 0
		for v = 0, 255 do
			if math.floor(v / 2 ^ bit) % 2 == 1 then
				ones = ones + hist[i][v]
			end
		end
		local freq = ones / COUNT
		local fixed
		if i == 7 and bit >= 4 then
			fixed = bit == 6 and 1 or 0 -- version 0100
		elseif i == 9 and bit >= 6 then
			fixed = bit == 7 and 1 or 0 -- variant 10
		end
		if fixed then
			if freq ~= fixed then
				fail(string.format("v4: byte %d bit %d = %.4f, expected %d", i - 1, bit, freq, fixed))
			end
		else
			worst = math.max(worst, math.abs(freq - 0.5))
			if math.abs(freq - 0.5) > tolerance then
				fail(string.format("v4: byte %d bit %d = %.5f", i - 1, bit, freq))
			end
		end
	end
end
print(string.format("v4: %d ids, %d repeats, worst bit 0.5 ± %.5f (tolerance %.5f)", COUNT, dups, worst, tolerance))

-- 3. Fuzzing: is_valid, version and parse against a Lua pattern on mutated and random strings
local ALPHABET = "0123456789abcdefABCDEF-gG {}\0\255x:"
local function random_char()
	local i = math.random(#ALPHABET)
	return ALPHABET:sub(i, i)
end

local function mutate(s)
	for _ = 1, math.random(0, 3) do
		local kind = math.random(3)
		local pos = math.random(#s + 1)
		if kind == 1 then
			s = s:sub(1, pos - 1) .. random_char() .. s:sub(pos + 1)
		elseif kind == 2 then
			s = s:sub(1, pos - 1) .. random_char() .. s:sub(pos)
		else
			s = s:sub(1, pos - 1) .. s:sub(pos + 1)
		end
	end
	return s
end

math.randomseed(9562)
local mismatches = 0
for n = 1, FUZZ do
	local s
	if n % 4 == 0 then
		local t = {}
		for k = 1, math.random(0, 40) do
			t[k] = string.char(math.random(0, 255))
		end
		s = table.concat(t)
	else
		s = mutate(uuid.v4())
	end
	local want = s:find(cases.PATTERN) ~= nil
	local ok = uuid.is_valid(s) == want
	if want then
		local bytes = uuid.parse(s)
		ok = ok and bytes and #bytes == 16 and uuid.format(bytes) == s:lower()
		local b6, b8 = s:sub(15, 15), s:sub(20, 20)
		local version = tonumber(b6, 16)
		local rfc = ("89abAB"):find(b8, 1, true) ~= nil
		ok = ok and uuid.version(s) == (rfc and version or nil)
	else
		ok = ok and uuid.parse(s) == nil and uuid.version(s) == nil
	end
	if not ok then
		mismatches = mismatches + 1
		fail(string.format("fuzz: %q", s))
	end
end
print(string.format("fuzz: %d strings, %d mismatches", FUZZ, mismatches))

-- 4. Speed
local function bench(name, n, f)
	local t = os.clock()
	for _ = 1, n do
		f()
	end
	print(string.format("%s: %.2f us", name, (os.clock() - t) / n * 1e6))
end
bench("v4", 200000, uuid.v4)
bench("v5 short name", 200000, function() return uuid.v5(uuid.NAMESPACE_DNS, "www.example.com") end)
bench("is_valid", 200000, function() return uuid.is_valid(uuid.NAMESPACE_DNS) end)

if failed > 0 then
	print(failed .. " checks failed")
	os.exit(1)
end
print("all passed")
