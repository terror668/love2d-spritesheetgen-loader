-- A console test runner: every test(fn) runs inside pcall; a failing one fails the process.
local M = { passed = 0, failed = 0 }

local function show(v, depth)
	depth = depth or 0
	local kind = type(v)
	if kind == "string" then return string.format("%q", v) end
	if kind ~= "table" or depth > 2 then return kind == "table" and "{…}" or tostring(v) end
	local parts = {}
	for k, value in pairs(v) do
		parts[#parts + 1] = tostring(k) .. "=" .. show(value, depth + 1)
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ", ") .. "}"
end

-- Deep equality; numbers compare with a relative tolerance, so 12 and 12.0 are the same on every Lua version.
local function same(a, b)
	if a == b then return true end
	local kind = type(a)
	if kind ~= type(b) then return false end
	if kind == "number" then return math.abs(a - b) < 1e-9 * math.max(1, math.abs(a), math.abs(b)) end
	if kind ~= "table" then return false end
	local n = 0
	for k, v in pairs(a) do
		if not same(v, b[k]) then return false end
		n = n + 1
	end
	for _ in pairs(b) do
		n = n - 1
	end
	return n == 0
end

local function note(label)
	return label and (" [" .. label .. "]") or ""
end

function M.show(v)
	return show(v)
end

function M.eq(actual, expected, label)
	if not same(actual, expected) then error("expected " .. show(expected) .. ", got " .. show(actual) .. note(label), 0) end
end

function M.ok(value, label)
	if not value then error("expected a truthy value, got " .. show(value) .. note(label), 0) end
end

function M.no(value, label)
	if value then error("expected nil or false, got " .. show(value) .. note(label), 0) end
end

--- Runs `fn`, which must throw a SheetError with this `code` whose message contains `pattern` (plain text). Returns it.
function M.throws(code, pattern, fn, label)
	local ok, err = pcall(fn)
	if ok then error("expected a " .. code .. " error, nothing was thrown" .. note(label), 0) end
	if type(err) ~= "table" or err.code ~= code then
		error(("expected a %s error, got %s"):format(code, show(err)) .. note(label), 0)
	end
	if pattern and not tostring(err):find(pattern, 1, true) then
		error(("expected the error %q to contain %q"):format(tostring(err), pattern) .. note(label), 0)
	end
	return err
end

function M.test(name, fn)
	local ok, err = xpcall(fn, function(e)
		return tostring(e)
	end)
	if ok then
		M.passed = M.passed + 1
		print("  ok    " .. name)
	else
		M.failed = M.failed + 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end

return M
