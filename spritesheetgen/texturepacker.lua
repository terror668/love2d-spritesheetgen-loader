--- TexturePacker JSON (hash or array), Aseprite JSON (hash plus `meta.frameTags`)
--- and single-image Phaser multi-atlas JSON.
local errx = require "spritesheetgen.error"
local json = require "spritesheetgen.json"
local C = require "spritesheetgen.check"
local options = require "spritesheetgen.options"
local order = require "spritesheetgen.order"

local M = {}

--- Frame rate of sources that carry no timing.
M.defaultFrameRate = 10

local nt = C.numtext

--- `nil` for a missing member and for JSON `null` alike.
local function get(t, key)
	local v = t[key]
	if v == json.null then return nil end
	return v
end

local function indexFrames(frames)
	local index = {}
	for i = 1, #frames do
		local f = frames[i]
		if index[f.name] then
			errx.throw("invalid-sheet", ('frame "%s"'):format(f.name), ('frame "%s": Duplicate frame name "%s".'):format(f.name, f.name))
		end
		index[f.name] = f
	end
	return index
end

local function checkInside(frames, meta)
	local w, h = meta.size.w, meta.size.h
	for i = 1, #frames do
		local f = frames[i]
		if f.frame.x + f.frame.w > w or f.frame.y + f.frame.h > h then
			errx.throw("invalid-sheet", nil, ('Frame "%s" extends outside the %s×%s sheet "%s".'):format(f.name, nt(w), nt(h), meta.image))
		end
	end
end

local function readMeta(root, optionImage, texture)
	local raw = C.isObject(root.meta) and root.meta or {}
	local ctx = C.SHEET:at("meta")
	local image = optionImage
	if image == nil and C.isObject(texture) then image = C.SHEET:at("textures[0].image"):text(texture.image) end
	if image == nil then
		if raw.image == nil then
			errx.throw("invalid-sheet", nil, "The sheet does not name its image (meta.image is missing); pass { image = ... } to set it.")
		end
		image = ctx:at("image"):text(raw.image)
	end
	local sheet = { image = image }
	if raw.size ~= nil then sheet.size = ctx:at("size"):size(raw.size) end
	for _, key in ipairs({ "app", "version", "format", "scale" }) do
		if type(raw[key]) == "string" then sheet[key] = raw[key] end
	end
	local meta = { sheet = sheet }
	if raw.frameRate ~= nil then meta.frameRate = ctx:at("frameRate"):positive(raw.frameRate) end
	if type(raw.loop) == "boolean" then meta.loop = raw.loop end
	return meta
end

local function readFrame(name, data)
	name = C.SHEET:at("frame name"):text(name)
	local ctx = C.SHEET:at(('frame "%s"'):format(name))
	local src = ctx:object(data)
	-- TexturePacker describes a rotated frame upright: frame.w and frame.h are the sprite's own size.
	local upright = ctx:at("frame"):rect(get(src, "frame"))
	local rotated = src.rotated == true
	local trimmed = src.trimmed == true
	-- Packed rotated, the frame lies on its side in the sheet, where it takes up height × width.
	local frame
	if rotated then
		frame = { x = upright.x, y = upright.y, w = upright.h, h = upright.w }
	else
		frame = upright
	end
	local sourceSize, spriteSourceSize
	-- Only a trimmed frame says where it sits in its untrimmed image (Aseprite writes string sizes otherwise).
	if trimmed then
		sourceSize = ctx:at("sourceSize"):size(get(src, "sourceSize"))
		spriteSourceSize = ctx:at("spriteSourceSize"):rect(get(src, "spriteSourceSize"))
		local w, h = upright.w, upright.h
		if spriteSourceSize.w ~= w or spriteSourceSize.h ~= h then
			ctx:fail(("spriteSourceSize (%s×%s) must match the frame (%s×%s%s)"):format(
				nt(spriteSourceSize.w), nt(spriteSourceSize.h), nt(w), nt(h),
				rotated and ", as TexturePacker writes a rotated frame: upright" or ""))
		end
		if spriteSourceSize.x + w > sourceSize.w or spriteSourceSize.y + h > sourceSize.h then
			ctx:fail(("the trimmed frame (%s×%s at %s,%s) does not fit inside sourceSize (%s×%s)"):format(
				nt(w), nt(h), nt(spriteSourceSize.x), nt(spriteSourceSize.y), nt(sourceSize.w), nt(sourceSize.h)))
		end
	else
		sourceSize = { w = upright.w, h = upright.h }
		spriteSourceSize = { x = 0, y = 0, w = upright.w, h = upright.h }
	end
	local pivot, pivotKey = get(src, "pivot"), "pivot"
	if pivot == nil then
		pivot, pivotKey = get(src, "anchor"), "anchor"
	end
	return {
		name = name,
		frame = frame,
		rotated = rotated,
		trimmed = trimmed,
		spriteSourceSize = spriteSourceSize,
		sourceSize = sourceSize,
		pivot = pivot and ctx:at(pivotKey):point(pivot) or nil,
		duration = get(src, "duration") and ctx:at("duration"):positive(get(src, "duration")) or nil,
	}
end

local function readFrames(root)
	local raw, label
	if json.isArray(root.textures) then
		if #root.textures ~= 1 then
			errx.throw("invalid-sheet", nil, ('Only single-image atlases are supported; "textures" has %d entries.'):format(#root.textures))
		end
		raw = C.SHEET:at("textures[0]"):object(root.textures[1]).frames
		label = "textures[0].frames"
	else
		raw, label = root.frames, "frames"
	end
	local names, datas = {}, {}
	if C.isObject(raw) then
		for _, key in ipairs(json.keys(raw)) do
			names[#names + 1] = key
			datas[#datas + 1] = raw[key]
		end
	elseif json.isArray(raw) then
		for i = 1, #raw do
			local data = raw[i]
			names[i] = C.isObject(data) and get(data, "filename") or nil
			datas[i] = data
		end
	elseif raw == nil then
		errx.throw("invalid-sheet", nil, ('Missing "%s".'):format(label))
	else
		errx.throw("invalid-sheet", nil, ('"%s" must be an object (JSON hash) or an array (JSON array) of frames, got %s.'):format(label, C.describe(raw)))
	end
	if #datas == 0 then errx.throw("invalid-sheet", nil, ('"%s" is empty.'):format(label)) end
	local frames = {}
	for i = 1, #datas do
		frames[i] = readFrame(names[i], datas[i])
	end
	return frames
end

local function rateFrom(frames)
	local total, timed = 0, 0
	for i = 1, #frames do
		local d = frames[i].duration
		if d then
			total, timed = total + d, timed + 1
		end
	end
	if timed == 0 then return nil end
	return (1000 * timed) / total
end

--- Animation lists: TexturePacker `animations`, else Aseprite `meta.frameTags`, else one animation over every frame.
local function readLists(root, frames, defaultName, sort)
	local lists = {}
	if root.animations ~= nil then
		local ctx = C.SHEET:at("animations")
		local animations = ctx:object(root.animations)
		for _, name in ipairs(json.keys(animations)) do
			local listCtx = ctx:at(name)
			local list = listCtx:array(animations[name])
			if #list == 0 then listCtx:fail("must list at least one frame") end
			local names = {}
			for i = 1, #list do
				names[i] = listCtx:text(list[i])
			end
			lists[#lists + 1] = { name = ctx:at("name"):text(name), frames = names }
		end
		return lists
	end
	local meta = root.meta
	if meta ~= nil and meta.frameTags ~= nil then
		local ctx = C.SHEET:at("meta.frameTags")
		for _, tag in ipairs(ctx:array(meta.frameTags)) do
			local t = C.SHEET:at("meta.frameTags[]"):object(tag)
			local name = C.SHEET:at("meta.frameTags[].name"):text(t.name)
			local tagCtx = C.SHEET:at(('meta.frameTags "%s"'):format(name))
			local from = tagCtx:at("from"):integer(t.from, 0)
			local to = tagCtx:at("to"):integer(t.to, 0)
			if to < from or to >= #frames then
				tagCtx:fail(("must cover existing frames (from %s to %s of %d)"):format(nt(from), nt(to), #frames))
			end
			local direction = t.direction
			if direction == nil or direction == json.null then direction = "forward" end
			if direction ~= "forward" and direction ~= "reverse" and direction ~= "pingpong" then
				tagCtx:at("direction"):fail('must be "forward", "reverse" or "pingpong", got ' .. C.describe(direction))
			end
			local names = {}
			for i = from, to do
				names[#names + 1] = frames[i + 1].name
			end
			if direction == "reverse" then
				local n = #names
				for i = 1, math.floor(n / 2) do
					names[i], names[n + 1 - i] = names[n + 1 - i], names[i]
				end
			elseif direction == "pingpong" then
				for i = #names - 1, 2, -1 do
					names[#names + 1] = names[i]
				end
			end
			lists[#lists + 1] = { name = name, frames = names }
		end
		return lists
	end
	local ordered = frames
	if sort then
		ordered = {}
		for i = 1, #frames do
			ordered[i] = frames[i]
		end
		table.sort(ordered, function(a, b)
			return order.compare(a.name, b.name)
		end)
	end
	local names = {}
	for i = 1, #ordered do
		names[i] = ordered[i].name
	end
	lists[1] = { name = defaultName or "default", frames = names }
	return lists
end

--- `source` is JSON text or an already decoded table. `options`: frameRate, loop, image, pivot,
--- defaultAnimationName, sortFrames.
function M.parse(source, opts)
	if type(source) == "string" then source = json.decode(source) end
	local root = C.new("invalid-json"):object(source)
	opts = opts or {}
	local ctx = C.OPTION
	ctx:object(opts)
	local o = options.resolve(opts)
	local defaultName
	if opts.defaultAnimationName ~= nil then defaultName = ctx:at("defaultAnimationName"):text(opts.defaultAnimationName) end
	local frames = readFrames(root)
	if o.pivot then
		for i = 1, #frames do
			if not frames[i].pivot then frames[i].pivot = { x = o.pivot.x, y = o.pivot.y } end
		end
	end
	local texture = json.isArray(root.textures) and root.textures[1] or nil
	local meta = readMeta(root, o.image, texture)
	if meta.sheet.size then checkInside(frames, meta.sheet) end
	local index = indexFrames(frames)
	local loop = o.loop
	if loop == nil then loop = meta.loop end
	if loop == nil then loop = true end
	local lists = readLists(root, frames, defaultName, opts.sortFrames == true)
	local animations = {}
	for i, list in ipairs(lists) do
		local members = {}
		for k, frameName in ipairs(list.frames) do
			local f = index[frameName]
			if not f then
				local path = C.SHEET:at("animations"):at(list.name).path
				errx.throw("invalid-sheet", path, ('Animation "%s" references unknown frame "%s".'):format(list.name, frameName))
			end
			members[k] = f
		end
		local rate = o.frameRate
		if rate == nil then rate = meta.frameRate end
		if rate == nil then rate = rateFrom(members) end
		if rate == nil then rate = M.defaultFrameRate end
		animations[i] = { name = list.name, frames = list.frames, frameRate = rate, loop = loop }
	end
	return { meta = meta.sheet, frames = frames, animations = animations }
end

return M
