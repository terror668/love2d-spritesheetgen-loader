-- The whole suite with one command, on Lua 5.1 to 5.5 and LuaJIT: `lua tests/run.lua`. Exits 1 when a test fails.
local here = arg and arg[0] or "tests/run.lua"
local dir = here:match("^(.*)[/\\][^/\\]*$") or "."
local root = dir .. "/.."
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path

local t = dofile(dir .. "/harness.lua")
local json = require "spritesheetgen.json"

local function read(name)
	local f = assert(io.open(dir .. "/fixtures/" .. name, "rb"))
	local data = f:read("*a")
	f:close()
	return data
end
-- `fixtures("x.json")` decodes a fixture afresh, `fixtures.text("x.png")` reads one as is.
local fixtures = setmetatable({ text = read }, { __call = function(_, name)
	return json.decode(read(name))
end })

for _, file in ipairs({ "test_json", "test_texturepacker", "test_grid_export", "test_animation", "test_love_stub" }) do
	dofile(dir .. "/" .. file .. ".lua")(t, fixtures)
end

print(("%d passed, %d failed, %d total"):format(t.passed, t.failed, t.passed + t.failed))
os.exit(t.failed == 0 and 0 or 1)
