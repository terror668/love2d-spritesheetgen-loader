-- Runs the library inside the real engine: `love tests/love` (on a headless machine: `xvfb-run -a love tests/love`).
-- Draws the frames of a sheet with rotated and trimmed frames onto a canvas and checks where their pixels land.
-- Exits 0 when every check passes, 1 otherwise.
local fails, checks = {}, 0

local function check(cond, label)
	checks = checks + 1
	if cond then
		print("  ok    " .. label)
	else
		fails[#fails + 1] = label
		print("  FAIL  " .. label)
	end
end

function love.load()
	local ok, err = xpcall(function()
		-- Run as `love tests/love`, the source directory is tests/love and its base directory is tests.
		local root = love.filesystem.getSourceBaseDirectory() .. "/.."
		package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
		local core = require "spritesheetgen"
		local L = require "spritesheetgen.love"

		local function read(path)
			local f = assert(io.open(root .. "/" .. path, "rb"))
			local data = f:read("*a")
			f:close()
			return data
		end
		local image = love.graphics.newImage(love.filesystem.newFileData(read("tests/fixtures/rotated.png"), "rotated.png"))
		image:setFilter("nearest", "nearest")
		local sheet = L.new(image, core.parse(read("tests/fixtures/rotated.json")))
		check(#sheet.quads == 4, "LÖVE " .. love.getVersion() .. ", " .. _VERSION .. ": four Quads built")

		local W, H = 64, 48
		local canvas = love.graphics.newCanvas(W, H)

		-- Draws, then returns a function that classifies the pixel at (x, y): "R" "G" "B" "Y" or "." for transparent.
		local function render(draw)
			love.graphics.setCanvas(canvas)
			love.graphics.clear(0, 0, 0, 0)
			draw()
			love.graphics.setCanvas()
			local data = canvas:newImageData()
			return function(x, y)
				local r, g, b, a = data:getPixel(x, y) -- LÖVE 11: 0..1
				if a < 0.5 then return "." end
				if r > 0.5 and g > 0.5 then return "Y" end
				return r > 0.5 and "R" or g > 0.5 and "G" or b > 0.5 and "B" or "?"
			end
		end

		-- The fixture's pixels are red top-left, green top-right, blue bottom-left, yellow bottom-right, each upright.
		local cases = {
			{ "a plain frame lands where its origin says", { "plain.png", 10, 10, 0, 1, 1, 0, 0 },
				{ { 12, 13, "R" }, { 16, 13, "G" }, { 12, 19, "B" }, { 16, 19, "Y" }, { 9, 9, "." }, { 18, 22, "." } } },
			{ "a trimmed frame keeps its place inside the untrimmed image", { "trimmed.png", 10, 10, 0, 1, 1, 0, 0 },
				{ { 15, 17, "R" }, { 20, 17, "G" }, { 15, 21, "B" }, { 20, 21, "Y" }, { 10, 10, "." }, { 12, 14, "." } } },
			{ "a rotated and trimmed frame is drawn upright", { "turned.png", 10, 10, 0, 1, 1, 0, 0 },
				{ { 14, 12, "R" }, { 19, 12, "G" }, { 14, 15, "B" }, { 19, 15, "Y" }, { 10, 10, "." }, { 11, 12, "." }, { 22, 12, "." } } },
			{ "a rotated untrimmed frame is drawn upright", { "turned_plain.png", 10, 10, 0, 1, 1, 0, 0 },
				{ { 12, 11, "R" }, { 16, 11, "G" }, { 12, 13, "B" }, { 16, 13, "Y" }, { 19, 10, "." } } },
			{ "the pivot is the default origin", { "turned.png", 30, 20 },
				{ { 26, 17, "R" }, { 31, 17, "G" }, { 26, 20, "B" }, { 31, 20, "Y" } } },
			{ "sx = -1 mirrors a rotated frame around its origin", { "turned.png", 30, 20, 0, -1, 1, 0, 0 },
				{ { 26, 22, "R" }, { 21, 22, "G" }, { 26, 25, "B" }, { 21, 25, "Y" } } },
			{ "a 90 degree turn on top of a rotated frame", { "turned.png", 30, 20, math.pi / 2, 1, 1, 0, 0 },
				{ { 28, 24, "R" }, { 28, 29, "G" }, { 25, 24, "B" }, { 25, 29, "Y" } } },
			{ "scale 2 on a rotated frame", { "turned.png", 2, 2, 0, 2, 2, 0, 0 },
				{ { 10, 6, "R" }, { 20, 6, "G" }, { 10, 12, "B" }, { 20, 12, "Y" } } },
			{ "a turn with a non-uniform scale on a rotated frame", { "turned.png", 40, 4, math.pi / 2, 2, 3, 0, 0 },
				{ { 32, 13, "R" }, { 32, 22, "G" }, { 23, 12, "B" }, { 23, 22, "Y" } } },
			{ "a shear (kx = 1) on a rotated frame", { "turned.png", 10, 10, 0, 1, 1, 0, 0, 1, 0 },
				{ { 16, 12, "R" }, { 21, 12, "G" }, { 19, 15, "B" }, { 24, 15, "Y" } } },
		}
		for _, case in ipairs(cases) do
			local args = case[2]
			local pixel = render(function()
				sheet:draw(args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9], args[10])
			end)
			local got = {}
			for _, sample in ipairs(case[3]) do
				got[#got + 1] = ("%d,%d=%s"):format(sample[1], sample[2], pixel(sample[1], sample[2]))
			end
			local expected = {}
			for _, sample in ipairs(case[3]) do
				expected[#expected + 1] = ("%d,%d=%s"):format(sample[1], sample[2], sample[3])
			end
			check(table.concat(got, " ") == table.concat(expected, " "), case[1] .. ": " .. table.concat(got, " "))
		end

		local anim = sheet:animation("default")
		check(anim.frameName == "plain.png", "an animation starts on its first frame")
		anim:update(0.22)
		check(anim.frameName == "turned.png", "an animation advances with update(dt): " .. anim.frameName)
		local pixel = render(function()
			anim:draw(10, 10, 0, 1, 1, 0, 0)
		end)
		check(pixel(14, 12) == "R" and pixel(19, 15) == "Y", "the animation draws its current frame upright")
	end, debug.traceback)
	if not ok then
		fails[#fails + 1] = "the run itself failed"
		print(err)
	end
	print(("%d checks, %d failed"):format(checks, #fails))
	love.event.quit(#fails == 0 and 0 or 1)
end
