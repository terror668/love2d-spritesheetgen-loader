-- The LÖVE adapter against a stub `love`: the Quads it builds and the arguments it hands to love.graphics.draw.
-- The same draws are checked pixel by pixel in the real engine by tests/love/main.lua.
return function(t, fixtures)
	local real = require("spritesheetgen").parse(fixtures("rotated.json"))
	local drawn = {}
	local fake = setmetatable({}, { __index = { getDimensions = function() return 64, 32 end } })
	love = { graphics = {
		newQuad = function(x, y, w, h, sw, sh)
			return { x, y, w, h, sw, sh }
		end,
		draw = function(image, quad, ...)
			drawn[#drawn + 1] = { image = image, quad = quad, ... }
		end,
	} }
	local L = require "spritesheetgen.love"

	local function last()
		return drawn[#drawn]
	end
	local function args(call)
		local out = {}
		for i = 1, 9 do
			out[i] = call[i]
		end
		return out
	end

	local sheet = L.new(fake, real)

	t.test("love: one Quad per frame, a rotated one as it lies in the image", function()
		t.eq(#sheet.quads, 4)
		t.eq(sheet:quad("plain.png"), { 0, 0, 8, 12, 64, 32 })
		t.eq(sheet:quad("turned.png"), { 24, 0, 6, 10, 64, 32 })
		t.eq(sheet:frame("turned.png").sourceSize, { w = 16, h = 10 })
	end)

	t.test("love: a plain frame is drawn with the origin moved into the trimmed frame", function()
		sheet:draw("trimmed.png", 10, 20, 0.5, 2, 3, 4, 5, 0.1, 0.2)
		t.eq(args(last()), { 10, 20, 0.5, 2, 3, 4 - 3, 5 - 5, 0.1, 0.2 })
		t.eq(last().image, fake)
		t.eq(last().quad, sheet:quad("trimmed.png"))
	end)

	t.test("love: a rotated frame is turned back: the angle shifts and scales and shear swap with it", function()
		sheet:draw("turned.png", 10, 20, 0.5, 2, 3, 8, 5, 0.1, 0.2)
		-- The origin (8, 5) is the pivot; inside the upright trimmed frame it is (6, 4).
		t.eq(args(last()), { 10, 20, 0.5 - math.pi / 2, 3, 2, 6 - 4, 6, -0.2, -0.1 })
		t.eq(last().quad, sheet:quad("turned.png"))
	end)

	t.test("love: the pivot is the default origin, an explicit one wins, no pivot means the top-left", function()
		sheet:draw("turned.png", 0, 0)
		t.eq(args(last()), { 0, 0, -math.pi / 2, 1, 1, 2, 6, 0, 0 })
		sheet:draw("turned.png", 0, 0, nil, nil, nil, 0, 0)
		t.eq(args(last()), { 0, 0, -math.pi / 2, 1, 1, 7, -2, 0, 0 })
		sheet:draw("turned_plain.png", 0, 0)
		t.eq(args(last()), { 0, 0, -math.pi / 2, 1, 1, 5, 0, 0, 0 })
		sheet:draw("plain.png", 3, 4)
		t.eq(args(last()), { 3, 4, 0, 1, 1, 0, 0, 0, 0 })
	end)

	t.test("love: an animation follows its player and draws the current frame", function()
		local a = sheet:animation("default")
		t.eq(a.frameName, "plain.png")
		a:update(0.22)
		t.eq(a.frameName, "turned.png")
		t.eq(a.index, 3)
		a:draw(7, 8)
		t.eq(last().quad, sheet:quad("turned.png"))
		t.eq(last()[1], 7)
		a:reset()
		t.eq(a.frameName, "plain.png")
		t.no(a.done)
	end)

	t.test("love: a frame outside the image, an unknown name and wrong arguments are errors", function()
		local small = setmetatable({}, { __index = { getDimensions = function() return 36, 32 end } })
		t.throws("invalid-sheet", 'frame "turned_plain.png": extends outside the 36×32 image', function()
			L.new(small, real)
		end)
		t.throws("invalid-option", 'Frame "ghost" is not in the sheet', function()
			sheet:quad("ghost")
		end)
		t.throws("invalid-option", "Expected a love.Image and a parsed sheet", function()
			L.new(5, real)
		end)
	end)

	love = nil
end
