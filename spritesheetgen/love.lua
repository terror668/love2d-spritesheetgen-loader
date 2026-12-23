--- LÖVE adapter: one Quad per frame, `sheet:draw(name, x, y, ...)` with the parameters of `love.graphics.draw`,
--- and an animation object driven by `update(dt)`. Rotated and trimmed frames are drawn upright and in place.
local core = require "spritesheetgen"
local errx = require "spritesheetgen.error"
local C = require "spritesheetgen.check"

local Sheet, Anim = {}, {}
Sheet.__index = Sheet
Anim.__index = function(t, key)
	return rawget(Anim, key) or t.player[key]
end

local M = {}

local function graphics()
	local g = love and love.graphics
	if not g then
		errx.throw("invalid-option", nil, "spritesheetgen.love needs LÖVE (the global `love`); require it from inside the game")
	end
	return g
end

local function build(image, parsed)
	local ok = (type(image) == "userdata" or type(image) == "table") and type(image.getDimensions) == "function"
	if not ok or type(parsed) ~= "table" or type(parsed.frames) ~= "table" then
		errx.throw("invalid-option", nil, "Expected a love.Image and a parsed sheet (what spritesheetgen.parse returns)")
	end
	local iw, ih = image:getDimensions()
	local quads, byName = {}, {}
	for i, f in ipairs(parsed.frames) do
		local r = f.frame
		if r.x + r.w > iw or r.y + r.h > ih then
			errx.throw("invalid-sheet", ('frame "%s"'):format(f.name), ('frame "%s": extends outside the %s×%s image'):format(f.name, C.numtext(iw), C.numtext(ih)))
		end
		quads[i] = graphics().newQuad(r.x, r.y, r.w, r.h, iw, ih)
		byName[f.name] = i
	end
	return setmetatable({ image = image, sheet = parsed, quads = quads, byName = byName }, Sheet)
end

--- `image` is a love.Image; `parsed` the sheet that describes it.
function M.new(image, parsed)
	return build(image, parsed)
end

--- Loads the image from the game's source directory and parses `source` (JSON text or a table).
function M.load(imagePath, source, opts)
	return build(graphics().newImage(imagePath), core.parse(source, opts))
end

--- Reads `jsonPath` with love.filesystem and loads `imagePath` with it: `SS.loadFiles("hero.png", "hero.json")`.
--- (love.filesystem.read returns two values, so it does not inline well into `load`.)
function M.loadFiles(imagePath, jsonPath, opts)
	local source = love.filesystem.read(jsonPath)
	if not source then
		errx.throw("invalid-option", nil, ("Cannot read %s from the game's source directory"):format(jsonPath))
	end
	return build(graphics().newImage(imagePath), core.parse(source, opts))
end

function Sheet:indexOf(name)
	local i = self.byName[name]
	if not i then
		errx.throw("invalid-option", nil, ("Frame %s is not in the sheet"):format(C.describe(name)))
	end
	return i
end

--- The Quad of frame `name`: the rectangle as the frame lies in the image.
function Sheet:quad(name)
	return self.quads[self:indexOf(name)]
end

--- The parsed frame called `name`.
function Sheet:frame(name)
	return self.sheet.frames[self:indexOf(name)]
end

--- Draws frame `name` like `love.graphics.draw(image, quad, x, y, r, sx, sy, ox, oy, kx, ky)`, with one difference:
--- the origin is given in the pixels of the untrimmed sprite, from its top-left (LÖVE counts from the frame's corner).
--- Left out, it is the frame's pivot, or the sprite's top-left when it has none.
function Sheet:draw(name, x, y, r, sx, sy, ox, oy, kx, ky)
	local i = self:indexOf(name)
	local f = self.sheet.frames[i]
	local source, trimmed = f.sourceSize, f.spriteSourceSize
	if ox == nil then ox = f.pivot and f.pivot.x * source.w or 0 end
	if oy == nil then oy = f.pivot and f.pivot.y * source.h or 0 end
	local ux, uy = ox - trimmed.x, oy - trimmed.y -- the same point inside the upright, trimmed frame
	if f.rotated then
		-- The frame lies on its side in the image, turned 90 degrees clockwise: turn it back, and swap what turns with it.
		graphics().draw(self.image, self.quads[i], x, y, (r or 0) - math.pi / 2, sy or 1, sx or 1, f.frame.w - uy, ux, -(ky or 0), -(kx or 0))
	else
		graphics().draw(self.image, self.quads[i], x, y, r or 0, sx or 1, sy or 1, ux, uy, kx or 0, ky or 0)
	end
end

--- A fresh playback of animation `name`: `update(dt)`, `draw(x, y, ...)`, `reset()`, `frameName`, `index`, `done`.
function Sheet:animation(name)
	return setmetatable({ sheet = self, name = name, player = core.Player.new(self.sheet, name) }, Anim)
end

function Anim:update(dt)
	self.player:update(dt)
end

function Anim:seek(seconds)
	self.player:seek(seconds)
end

function Anim:reset()
	self.player:reset()
end

function Anim:draw(x, y, r, sx, sy, ox, oy, kx, ky)
	self.sheet:draw(self.player.frameName, x, y, r, sx, sy, ox, oy, kx, ky)
end

return M
