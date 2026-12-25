-- Shared test cases for the uuid module. Run both on the host (test/host.sh) and in the engine
-- (example/example.script). Byte escapes are decimal: Lua 5.1 has no \x.

local vectors = require "test.vectors"

local M = {}

M.PATTERN = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
local V4_PATTERN = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-4%x%x%x%-[89ab]%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"

local function pack(...)
	return { n = select("#", ...), ... }
end

local function show(t)
	local out = {}
	for i = 1, t.n do
		local v = t[i]
		out[i] = type(v) == "string" and string.format("%q", v) or tostring(v)
	end
	return table.concat(out, ", ")
end

function M.run(log)
	local passed, failed = 0, 0

	local function report(name, ok, detail)
		if ok then
			passed = passed + 1
		else
			failed = failed + 1
			if failed <= 20 then
				log("FAIL " .. name .. (detail and (": " .. detail) or ""))
			end
		end
	end

	-- check(name, function, expected values...) compares every returned value
	local function check(name, f, ...)
		local want = pack(...)
		local got = pack(pcall(f))
		local ok = got[1] and got.n - 1 == want.n
		if ok then
			for i = 1, want.n do
				if got[i + 1] ~= want[i] then
					ok = false
				end
			end
		end
		table.remove(got, 1)
		got.n = got.n - 1
		report(name, ok, "got " .. show(got) .. ", want " .. show(want))
	end

	-- The call must raise an error; text is a part of its message
	local function throws(name, f, text)
		local ok, err = pcall(f)
		report(name, not ok and (not text or tostring(err):find(text, 1, true) ~= nil),
			ok and "no error" or tostring(err))
	end

	-- Constants
	check("NIL", function() return uuid.NIL end, "00000000-0000-0000-0000-000000000000")
	check("MAX", function() return uuid.MAX end, "ffffffff-ffff-ffff-ffff-ffffffffffff")
	check("NAMESPACE_DNS", function() return uuid.NAMESPACE_DNS end, "6ba7b810-9dad-11d1-80b4-00c04fd430c8")
	check("NAMESPACE_URL", function() return uuid.NAMESPACE_URL end, "6ba7b811-9dad-11d1-80b4-00c04fd430c8")
	check("NAMESPACE_OID", function() return uuid.NAMESPACE_OID end, "6ba7b812-9dad-11d1-80b4-00c04fd430c8")
	check("NAMESPACE_X500", function() return uuid.NAMESPACE_X500 end, "6ba7b814-9dad-11d1-80b4-00c04fd430c8")

	-- v5 against Python
	for i, v in ipairs(vectors) do
		local ns = uuid[v[1]] or v[1]
		local name = type(v[2]) == "table" and string.rep(v[2][1], v[2][2]) or v[2]
		check("v5 #" .. i, function() return uuid.v5(ns, name) end, v[3])
	end
	-- Numbers as strings lose digits after the 14th: both would be "1e+14"
	check("v5 long ids in strings", function()
		return uuid.v5(uuid.NAMESPACE_DNS, "100000000000000") ~= uuid.v5(uuid.NAMESPACE_DNS, "100000000000001")
	end, true)
	check("v5 long id", function() return uuid.v5(uuid.NAMESPACE_DNS, "100000000000001") end,
		"e868bb05-b7f0-5c0d-ad01-105af6501ea5")
	check("v5 name after zero byte", function()
		return uuid.v5(uuid.NAMESPACE_DNS, "a\0b") ~= uuid.v5(uuid.NAMESPACE_DNS, "a\0c")
			and uuid.v5(uuid.NAMESPACE_DNS, "a\0") ~= uuid.v5(uuid.NAMESPACE_DNS, "a")
	end, true)
	throws("v5 namespace not a uuid", function() return uuid.v5("6ba7b810-9dad-11d1-80b4-00c04fd430c", "x") end,
		"uuid.v5: namespace must be a uuid string")
	throws("v5 namespace nil", function() return uuid.v5(nil, "x") end, "uuid.v5: namespace must be a string, got nil")
	throws("v5 name nil", function() return uuid.v5(uuid.NAMESPACE_DNS, nil) end, "uuid.v5: name must be a string, got nil")
	throws("v5 no name", function() return uuid.v5(uuid.NAMESPACE_DNS) end, "got no value")
	throws("v5 name table", function() return uuid.v5(uuid.NAMESPACE_DNS, {}) end, "got table")
	throws("v5 no arguments", function() return uuid.v5() end, "uuid.v5: namespace must be a string, got no value")

	-- Every type except a string is an error with the function, the argument and the type in it.
	-- The last number is 16 characters long as a string: format must not take it for bytes
	local wrong = {
		{ "nil", nil }, { "boolean", true }, { "number", 123 }, { "number", 100000000000000 },
		{ "table", {} }, { "function", print }, { "userdata", newproxy() },
		{ "thread", coroutine.create(function() end) }, { "number", 0.12345678901234 },
	}
	check("16-character number", function() return #tostring(wrong[#wrong][2]) end, 16)
	for i, w in ipairs(wrong) do
		local name, value = w[1], w[2]
		local case = " wrong type #" .. i .. " " .. name
		throws("v5 namespace" .. case, function() return uuid.v5(value, "x") end,
			"uuid.v5: namespace must be a string, got " .. name)
		throws("v5 name" .. case, function() return uuid.v5(uuid.NAMESPACE_DNS, value) end,
			"uuid.v5: name must be a string, got " .. name)
		throws("format" .. case, function() return uuid.format(value) end,
			"uuid.format: bytes must be a string, got " .. name)
		-- Checks of external values never raise
		check("is_valid" .. case, function() return uuid.is_valid(value) end, false)
		check("version" .. case, function() return uuid.version(value) end, nil)
		check("parse" .. case, function() return uuid.parse(value) end, nil, "not a uuid string")
	end

	-- v4: format, version, variant, no repeats
	local seen, bad, dups = {}, 0, 0
	for _ = 1, 10000 do
		local id = uuid.v4()
		if not id:find(V4_PATTERN) or uuid.version(id) ~= 4 then
			bad = bad + 1
		end
		if seen[id] then
			dups = dups + 1
		end
		seen[id] = true
	end
	report("v4 format and version", bad == 0, bad .. " of 10000")
	report("v4 no repeats", dups == 0, dups .. " repeats")
	check("v4 ignores arguments", function() return #uuid.v4(1, "x") end, 36)

	-- is_valid
	local valid = {
		uuid.NIL, uuid.MAX, uuid.NAMESPACE_DNS,
		"6BA7B810-9DAD-11D1-80B4-00C04FD430C8", "6ba7B810-9Dad-11d1-80b4-00c04fd430c8",
		"01234567-89ab-cdef-0123-456789abcdef",
	}
	for _, s in ipairs(valid) do
		check("is_valid " .. s, function() return uuid.is_valid(s) end, true)
	end
	local invalid = {
		"", "6ba7b810-9dad-11d1-80b4-00c04fd430c", "6ba7b810-9dad-11d1-80b4-00c04fd430c80",
		"6ba7b8109dad11d180b400c04fd430c8", "{6ba7b810-9dad-11d1-80b4-00c04fd430c8}",
		"urn:uuid:6ba7b810-9dad-11d1-80b4-00c04fd430c8", "6ba7b810-9dad-11d1-80b4-00c04fd430cg",
		"6ba7b8109-dad-11d1-80b4-00c04fd430c8", "6ba7b810-9dad-11d1-80b4-00c04fd430c\0",
		" ba7b810-9dad-11d1-80b4-00c04fd430c8", "6ba7b810-9dad-11d1-80b4_00c04fd430c8",
		"6ba7b810-9dad-11d1-80b4-00c04fd430\208\176",
	}
	for i, s in ipairs(invalid) do
		check("is_valid bad #" .. i, function() return uuid.is_valid(s) end, false)
	end
	check("is_valid nil", function() return uuid.is_valid() end, false)
	check("is_valid number", function() return uuid.is_valid(12345678) end, false)
	check("is_valid table", function() return uuid.is_valid({}) end, false)

	-- version
	check("version v5", function() return uuid.version(uuid.v5(uuid.NAMESPACE_URL, "x")) end, 5)
	check("version namespace (v1)", function() return uuid.version(uuid.NAMESPACE_DNS) end, 1)
	check("version v8", function() return uuid.version("00000000-0000-8000-8000-000000000000") end, 8)
	check("version uppercase", function() return uuid.version("6BA7B810-9DAD-41D1-B0B4-00C04FD430C8") end, 4)
	check("version NIL", function() return uuid.version(uuid.NIL) end, nil)
	check("version MAX", function() return uuid.version(uuid.MAX) end, nil)
	check("version Microsoft variant", function() return uuid.version("00000000-0000-4000-c000-000000000000") end, nil)
	check("version not a uuid", function() return uuid.version("hello") end, nil)
	check("version nil", function() return uuid.version() end, nil)

	-- parse and format
	local bytes = "\107\167\184\16\157\173\17\209\128\180\0\192\79\212\48\200"
	check("parse", function() return uuid.parse(uuid.NAMESPACE_DNS) end, bytes)
	check("parse uppercase", function() return uuid.parse("6BA7B810-9DAD-11D1-80B4-00C04FD430C8") end, bytes)
	check("parse bad", function() return uuid.parse("nope") end, nil, "not a uuid string")
	check("parse nil", function() return uuid.parse() end, nil, "not a uuid string")
	check("format", function() return uuid.format(bytes) end, uuid.NAMESPACE_DNS)
	check("format zeros", function() return uuid.format(string.rep("\0", 16)) end, uuid.NIL)
	check("format 255", function() return uuid.format(string.rep("\255", 16)) end, uuid.MAX)
	throws("format 15 bytes", function() return uuid.format(string.rep("\0", 15)) end, "uuid.format: 16 bytes expected, got 15")
	throws("format 17 bytes", function() return uuid.format(string.rep("\0", 17)) end, "got 17")
	throws("format no argument", function() return uuid.format() end, "uuid.format: bytes must be a string, got no value")
	local roundtrip = 0
	for _ = 1, 1000 do
		local id = uuid.v4()
		if uuid.format(uuid.parse(id:upper())) ~= id then
			roundtrip = roundtrip + 1
		end
	end
	report("parse then format", roundtrip == 0, roundtrip .. " of 1000")

	return passed, failed
end

return M
