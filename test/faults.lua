-- uuid.v4 on a broken random source: test/faults.c replaces it, test/host.sh runs every case.
--   lua faults.lua getrandom|urandom|error     which source must fill the id, or an error

require "uuid"

-- Bytes from faults.c with the version and the variant set
local WANT = {
	getrandom = "01020304-0506-4708-890a-0b0c0d0e0f10",
	urandom = "81828384-8586-4788-898a-8b8c8d8e8f90",
}
local want = assert(arg[1], "expected result is missing")

-- More calls than the descriptor limit in host.sh: an unclosed /dev/urandom would break the later ones
for i = 1, 200 do
	local ok, result = pcall(uuid.v4)
	if want == "error" then
		assert(not ok and result:find("uuid.v4: system random source failed", 1, true),
			"call " .. i .. ": want an error, got " .. tostring(result))
	else
		assert(ok and result == WANT[want], "call " .. i .. ": want " .. want .. ", got " .. tostring(result))
	end
end
assert(io.open("/dev/null")):close()

-- The rest of the module doesn't need the source
assert(uuid.v5(uuid.NAMESPACE_DNS, "www.example.com") == "2ed6657d-e927-568b-95e1-2665a8aea6a2")
