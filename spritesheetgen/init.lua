--- Pure-Lua sprite sheet reader: TexturePacker JSON (hash/array), Aseprite JSON, single-image Phaser
--- multi-atlas JSON, SpriteSheetGen export.json and uniform grids, turned into plain Lua tables.
--- Nothing here touches `love`, the file system or the network. `require "spritesheetgen.love"` adds LÖVE.
local errx = require "spritesheetgen.error"
local json = require "spritesheetgen.json"
local C = require "spritesheetgen.check"
local texturepacker = require "spritesheetgen.texturepacker"
local export = require "spritesheetgen.export"
local grid = require "spritesheetgen.grid"
local order = require "spritesheetgen.order"
local animation = require "spritesheetgen.animation"

local M = {
	version = "1.0.0",
	--- Frame rate of sources that carry no timing.
	defaultFrameRate = texturepacker.defaultFrameRate,
	error = errx,
	parseTexturePacker = texturepacker.parse,
	parseExport = export.parse,
	parseGrid = grid.parse,
	--- True when `a` sorts before `b`: alphabetical, digit runs compared as numbers.
	compareFrameNames = order.compare,
	--- The frame clock: `Player.new(sheet, "walk")`.
	Player = animation,
}

--- Detects the format of sprite sheet JSON and parses it. `source` is JSON text or an already decoded table.
function M.parse(source, opts)
	if type(source) == "string" then source = json.decode(source) end
	local root = C.new("invalid-json"):object(source)
	if root.frames ~= nil or root.textures ~= nil then return texturepacker.parse(root, opts) end
	if export.is(root) then return export.parse(root, opts) end
	errx.throw("unknown-format", nil,
		'Unrecognised sprite sheet JSON: expected TexturePacker "frames" (object or array), a Phaser "textures" array, or a SpriteSheetGen export.json (frameWidth, frameHeight, columns).')
end

--- The frame called `name`, or nil.
function M.frame(sheet, name)
	for i = 1, #sheet.frames do
		if sheet.frames[i].name == name then return sheet.frames[i] end
	end
	return nil
end

--- The animation called `name`, or nil.
function M.animation(sheet, name)
	for i = 1, #sheet.animations do
		if sheet.animations[i].name == name then return sheet.animations[i] end
	end
	return nil
end

return M
