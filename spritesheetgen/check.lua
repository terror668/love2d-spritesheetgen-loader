--- Reads typed values out of decoded JSON, throwing a SheetError that names the value.
local errx = require "spritesheetgen.error"
local json = require "spritesheetgen.json"

local C = {}
C.__index = C

local floor = math.floor
local sub = string.sub

local function finite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

--- `17`, `1.5`: whole numbers print without a decimal point on every Lua version.
function C.numtext(n)
	if not finite(n) then return tostring(n) end
	if n == floor(n) and math.abs(n) < 1e15 then return string.format("%d", n) end
	return (string.format("%.14g", n))
end

function C.isObject(value)
	return value ~= json.null and type(value) == "table" and not json.isArray(value)
end

--- How a value that failed a check is described in an error message.
function C.describe(value)
	local kind = type(value)
	if value == json.null then return "null" end
	if kind == "boolean" then return tostring(value) end
	if kind == "number" then return C.numtext(value) end
	if kind == "string" then return #value > 40 and '"' .. sub(value, 1, 40) .. '…"' or '"' .. value .. '"' end
	if kind == "table" then return json.isArray(value) and "an array" or "an object" end
	return kind
end

--- `code` is the error every failure under this context reports; `path` names the value, e.g. `options.frameRate`.
function C.new(code, path)
	return setmetatable({ code = code, path = path or "value" }, C)
end

function C:at(name)
	return C.new(self.code, self.path == "value" and name or (self.path .. "." .. name))
end

function C:fail(message)
	errx.throw(self.code, self.path, self.path .. ": " .. message)
end

function C:object(value)
	if not C.isObject(value) then self:fail("must be an object, got " .. C.describe(value)) end
	return value
end

function C:array(value)
	if not json.isArray(value) then self:fail("must be an array, got " .. C.describe(value)) end
	return value
end

function C:text(value, allowEmpty)
	if type(value) ~= "string" or (value == "" and not allowEmpty) then
		self:fail("must be a " .. (allowEmpty and "" or "non-empty ") .. "string, got " .. C.describe(value))
	end
	return value
end

function C:boolean(value)
	if type(value) ~= "boolean" then self:fail("must be a boolean, got " .. C.describe(value)) end
	return value
end

--- A finite number no smaller than `min`.
function C:number(value, min)
	if not finite(value) or value < min then
		self:fail("must be a number ≥ " .. C.numtext(min) .. ", got " .. C.describe(value))
	end
	return value
end

--- A finite number above zero.
function C:positive(value)
	if not finite(value) or value <= 0 then self:fail("must be a number > 0, got " .. C.describe(value)) end
	return value
end

--- A whole number no smaller than `min`.
function C:integer(value, min)
	local n = self:number(value, min)
	if n ~= floor(n) then self:fail("must be an integer ≥ " .. C.numtext(min) .. ", got " .. C.describe(value)) end
	return floor(n)
end

function C:rect(value)
	local r = self:object(value)
	return {
		x = self:at("x"):number(r.x, 0),
		y = self:at("y"):number(r.y, 0),
		w = self:at("w"):number(r.w, 1),
		h = self:at("h"):number(r.h, 1),
	}
end

function C:size(value)
	local s = self:object(value)
	return { w = self:at("w"):number(s.w, 1), h = self:at("h"):number(s.h, 1) }
end

function C:point(value)
	local p = self:object(value)
	if not finite(p.x) then self:at("x"):fail("must be a finite number, got " .. C.describe(p.x)) end
	if not finite(p.y) then self:at("y"):fail("must be a finite number, got " .. C.describe(p.y)) end
	return { x = p.x, y = p.y }
end

--- One whole number for both axes, or `{ x, y }`. Missing means zero.
function C:pair(value)
	if value == nil then return { x = 0, y = 0 } end
	if C.isObject(value) then return { x = self:at("x"):integer(value.x, 0), y = self:at("y"):integer(value.y, 0) } end
	local n = self:integer(value, 0)
	return { x = n, y = n }
end

C.SHEET = C.new("invalid-sheet")
C.OPTION = C.new("invalid-option", "options")

return C
