--- Cuts a uniform grid into frames, named `<framePrefix><index>` with zero-padded indexes, and wraps
--- them in one animation. `code` tells whether bad values come from the caller (default) or from a file.
local errx = require "spritesheetgen.error"
local C = require "spritesheetgen.check"

local M = {}

local nt, floor = C.numtext, math.floor

local function fail(code, message)
	errx.throw(code, nil, message)
end

function M.parse(options, code)
	code = code or "invalid-option"
	local ctx = C.new(code)
	if type(options) ~= "table" then C.new(code, "options"):fail("must be a table, got " .. C.describe(options)) end

	local columns = ctx:at("columns"):integer(options.columns, 1)
	local rows = options.rows == nil and 1 or ctx:at("rows"):integer(options.rows, 1)
	local cells = columns * rows
	local frameCount = options.frameCount
	if frameCount == nil then frameCount = cells else frameCount = ctx:at("frameCount"):integer(frameCount, 1) end
	if frameCount > cells then
		fail(code, ("frameCount (%s) exceeds the %s×%s grid (%s cells)."):format(nt(frameCount), nt(columns), nt(rows), nt(cells)))
	end

	local spacing = ctx:at("spacing"):pair(options.spacing)
	local offset = ctx:at("offset"):pair(options.offset)
	local hasCell = options.cellWidth ~= nil or options.cellHeight ~= nil
	if hasCell and (options.cellWidth == nil or options.cellHeight == nil) then
		fail(code, "cellWidth and cellHeight must be given together.")
	end
	local size
	if options.size ~= nil then
		local s = ctx:at("size"):object(options.size)
		size = { w = ctx:at("size.w"):integer(s.w, 1), h = ctx:at("size.h"):integer(s.h, 1) }
	end

	-- Cells derived from the sheet size take the remaining pixels; a leftover strip smaller than a column stays unused.
	local cell
	if hasCell then
		cell = { w = ctx:at("cellWidth"):integer(options.cellWidth, 1), h = ctx:at("cellHeight"):integer(options.cellHeight, 1) }
	elseif size then
		cell = {
			w = floor((size.w - 2 * offset.x - (columns - 1) * spacing.x) / columns),
			h = floor((size.h - 2 * offset.y - (rows - 1) * spacing.y) / rows),
		}
	else
		fail(code, "Give either the cell size (cellWidth and cellHeight) or the sheet size.")
	end
	local extent = {
		w = 2 * offset.x + columns * cell.w + (columns - 1) * spacing.x,
		h = 2 * offset.y + rows * cell.h + (rows - 1) * spacing.y,
	}
	if cell.w < 1 or cell.h < 1 then
		fail(code, ("No room for %s×%s cells of at least 1px inside %s×%s with this offset and spacing."):format(nt(columns), nt(rows), nt(size.w), nt(size.h)))
	end
	if size and (extent.w > size.w or extent.h > size.h) then
		fail(code, ("The %s×%s grid of %s×%s cells (%s×%s) does not fit inside the %s×%s sheet."):format(
			nt(columns), nt(rows), nt(cell.w), nt(cell.h), nt(extent.w), nt(extent.h), nt(size.w), nt(size.h)))
	end

	local prefix = options.framePrefix == nil and "frame_" or ctx:at("framePrefix"):text(options.framePrefix, true)
	local pad = math.max(2, #tostring(frameCount - 1))
	local pivot
	if options.pivot ~= nil then pivot = ctx:at("pivot"):point(options.pivot) end
	local frames = {}
	for i = 0, frameCount - 1 do
		local col, row = i % columns, floor(i / columns)
		local name = prefix .. string.format("%0" .. pad .. "d", i)
		frames[#frames + 1] = {
			name = name,
			frame = {
				x = offset.x + col * (cell.w + spacing.x),
				y = offset.y + row * (cell.h + spacing.y),
				w = cell.w,
				h = cell.h,
			},
			rotated = false,
			trimmed = false,
			spriteSourceSize = { x = 0, y = 0, w = cell.w, h = cell.h },
			sourceSize = { w = cell.w, h = cell.h },
			pivot = pivot,
		}
	end
	local names = {}
	for i = 1, #frames do
		names[i] = frames[i].name
	end
	local image = options.image == nil and "sheet.png" or ctx:at("image"):text(options.image)
	local animationName = options.animationName == nil and "default" or ctx:at("animationName"):text(options.animationName)
	local frameRate = options.frameRate == nil and 10 or ctx:at("frameRate"):positive(options.frameRate)
	local loop = options.loop == nil and true or ctx:at("loop"):boolean(options.loop)
	return {
		meta = { image = image, size = size or extent },
		frames = frames,
		animations = { { name = animationName, frames = names, frameRate = frameRate, loop = loop } },
	}
end

return M
