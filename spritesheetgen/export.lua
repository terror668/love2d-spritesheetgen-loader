--- A SpriteSheetGen `export.json`: a uniform grid plus its frame rate, animation name and repeat setting.
local errx = require "spritesheetgen.error"
local json = require "spritesheetgen.json"
local C = require "spritesheetgen.check"
local options = require "spritesheetgen.options"
local grid = require "spritesheetgen.grid"

local M = {}

--- A grid manifest with a cell size and a column count: the shape of a SpriteSheetGen `export.json`.
function M.is(source)
	return type(source.frameWidth) == "number" and type(source.frameHeight) == "number" and type(source.columns) == "number"
end

function M.parse(source, opts)
	if type(source) == "string" then source = json.decode(source) end
	local root = C.new("invalid-json"):object(source)
	if not M.is(root) then
		errx.throw("unknown-format", nil, "Not a SpriteSheetGen export.json: expected numeric frameWidth, frameHeight and columns.")
	end
	opts = opts or {}
	C.OPTION:object(opts)
	local o = options.resolve(opts)
	local sheet = C.SHEET
	-- `settings.ends` marks a one-off move (attack, jump) that does not repeat.
	local settings = C.isObject(root.settings) and root.settings or {}
	local name = type(root.animationName) == "string" and root.animationName ~= "" and root.animationName or "animation"
	local g = {
		columns = sheet:at("columns"):integer(root.columns, 1),
		cellWidth = sheet:at("frameWidth"):integer(root.frameWidth, 1),
		cellHeight = sheet:at("frameHeight"):integer(root.frameHeight, 1),
		framePrefix = name .. "_",
		animationName = name,
	}
	if root.rows ~= nil then g.rows = sheet:at("rows"):integer(root.rows, 1) end
	if root.frameCount ~= nil then g.frameCount = sheet:at("frameCount"):integer(root.frameCount, 1) end
	if root.width ~= nil and root.height ~= nil then
		g.size = { w = sheet:at("width"):integer(root.width, 1), h = sheet:at("height"):integer(root.height, 1) }
	end
	-- export.json never names its image: the file ships next to sheet.png.
	if o.image then g.image = o.image end
	if o.frameRate then
		g.frameRate = o.frameRate
	else
		g.frameRate = sheet:at("fps"):positive(root.fps)
	end
	g.loop = o.loop
	if g.loop == nil then g.loop = settings.ends ~= true end
	if o.pivot then g.pivot = o.pivot end
	return grid.parse(g, "invalid-sheet")
end

return M
