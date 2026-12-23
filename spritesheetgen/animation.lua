--- A frame clock with no drawing in it: `Player.new(sheet, "walk")`, then `update(dt)` and read `frameName`.
--- A frame with a `duration` (ms) shows for that long, any other for 1 / frameRate seconds.
local errx = require "spritesheetgen.error"
local C = require "spritesheetgen.check"

local Player = {}
Player.__index = Player

local M = {}

local floor = math.floor

function M.new(sheet, name)
	if type(sheet) ~= "table" or type(sheet.animations) ~= "table" then
		errx.throw("invalid-option", nil, "Player.new expects a parsed sheet and an animation name")
	end
	local names, anim = {}, nil
	for i = 1, #sheet.animations do
		local a = sheet.animations[i]
		names[i] = a.name
		if a.name == name then anim = a end
	end
	if not anim then
		errx.throw("invalid-option", nil, ("Animation %s is not in the sheet; it has: %s"):format(C.describe(name), table.concat(names, ", ")))
	end
	local byName = {}
	for i = 1, #sheet.frames do
		byName[sheet.frames[i].name] = sheet.frames[i]
	end
	local starts, frameNames = {}, {}
	local t = 0
	for i, frameName in ipairs(anim.frames) do
		local frame = byName[frameName]
		starts[i], frameNames[i] = t, frameName
		local duration = frame and frame.duration
		t = t + (duration and duration / 1000 or 1 / anim.frameRate)
	end
	return setmetatable({
		sheet = sheet,
		animation = anim,
		loop = anim.loop,
		frameNames = frameNames,
		starts = starts,
		totalTime = t,
		index = 1,
		elapsed = 0,
		frameName = frameNames[1],
		done = false,
	}, Player)
end

function Player:setPos(pos)
	local starts = self.starts
	local k = self.index
	if pos < starts[k] then k = 1 end
	while k < #starts and starts[k + 1] <= pos do
		k = k + 1
	end
	self.index = k
	self.elapsed = pos - starts[k]
	self.frameName = self.frameNames[k]
end

--- Advances by `dt` seconds. A looping animation wraps; one that plays once stops on its last frame with `done = true`.
function Player:update(dt)
	if type(dt) ~= "number" or dt ~= dt then
		errx.throw("invalid-option", "dt", "dt: must be a number, got " .. C.describe(dt))
	end
	if self.done or dt <= 0 then return end
	local pos = self.starts[self.index] + self.elapsed + dt
	local total = self.totalTime
	if self.loop then
		-- Whole cycles are folded arithmetically, so a large dt costs no more than a small one.
		pos = pos - floor(pos / total) * total
	else
		if pos >= total then
			pos, self.done = total, true
		end
	end
	self:setPos(pos)
end

--- Jumps to `seconds` into the animation (into the cycle, for a looping one).
function Player:seek(seconds)
	if type(seconds) ~= "number" or seconds ~= seconds then
		errx.throw("invalid-option", "seconds", "seconds: must be a number, got " .. C.describe(seconds))
	end
	local total = self.totalTime
	local pos = seconds
	if self.loop then
		pos = pos - floor(pos / total) * total
	else
		if pos < 0 then pos = 0 end
		self.done = pos >= total
		if self.done then pos = total end
	end
	self:setPos(pos)
end

function Player:reset()
	self.done = false
	self.index, self.elapsed = 1, 0
	self.frameName = self.frameNames[1]
end

return M
