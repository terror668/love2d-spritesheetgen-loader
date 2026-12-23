--- Everything this library throws. `code` is stable, `path` names the value when there is one,
--- `message` says what is wrong. `tostring(err)` gives the message.
local SheetError = {}
SheetError.__index = SheetError
SheetError.__tostring = function(self)
	return self.message
end
SheetError.__name = "SpriteSheetError"

local M = {}

local codes = {
	invalidJson = "invalid-json",
	unknownFormat = "unknown-format",
	invalidSheet = "invalid-sheet",
	invalidOption = "invalid-option",
}
M.codes = codes

function M.new(code, path, message)
	return setmetatable({ code = code, path = path, message = message }, SheetError)
end

function M.throw(code, path, message)
	error(M.new(code, path, message), 0)
end

function M.is(value)
	return type(value) == "table" and getmetatable(value) == SheetError
end

return M
