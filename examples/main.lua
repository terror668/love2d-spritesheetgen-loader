-- A four-frame pulse, described by a SpriteSheetGen-style export.json and played with love.update's dt.
local SS = require "spritesheetgen.love"

local anim

function love.load()
	local sheet = SS.loadFiles("sheet.png", "export.json")
	sheet.image:setFilter("nearest", "nearest")
	anim = sheet:animation("pulse")
end

function love.update(dt)
	anim:update(dt)
end

function love.draw()
	love.graphics.push("all")
	love.graphics.scale(8, 8)
	anim:draw(4, 3)
	love.graphics.pop()
	love.graphics.print(anim.frameName .. "  frame " .. anim.index, 12, 12)
end
