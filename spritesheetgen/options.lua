local C = require "spritesheetgen.check"

local M = {}

--- Reads the options every parser accepts (`frameRate`, `loop`, `image`, `pivot`), checking each one that is given.
function M.resolve(options)
	if options == nil then return {} end
	local ctx = C.OPTION
	ctx:object(options)
	local o = {}
	if options.frameRate ~= nil then o.frameRate = ctx:at("frameRate"):positive(options.frameRate) end
	if options.loop ~= nil then o.loop = ctx:at("loop"):boolean(options.loop) end
	if options.image ~= nil then o.image = ctx:at("image"):text(options.image) end
	if options.pivot ~= nil then o.pivot = ctx:at("pivot"):point(options.pivot) end
	return o
end

return M
