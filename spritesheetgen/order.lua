local M = {}

local byte, sub, tonumber = string.byte, string.sub, tonumber

local function digit(s, i)
	local c = byte(s, i)
	return c ~= nil and c >= 48 and c <= 57
end

local function runs(s)
	local out = {}
	local i = 1
	while i <= #s do
		local d = digit(s, i)
		local j = i + 1
		while j <= #s and digit(s, j) == d do
			j = j + 1
		end
		out[#out + 1] = { text = sub(s, i, j - 1), digit = d }
		i = j
	end
	return out
end

--- Alphabetical order, except that runs of digits compare as numbers: `walk_2` sorts before `walk_10`.
--- True when `a` sorts before `b`; also usable with table.sort.
function M.compare(a, b)
	local ra, rb = runs(a), runs(b)
	for k = 1, math.min(#ra, #rb) do
		local pa, pb = ra[k], rb[k]
		if pa.digit and pb.digit then
			local na, nb = tonumber(pa.text), tonumber(pb.text)
			if na ~= nb then return na < nb end
		elseif pa.text ~= pb.text then
			return pa.text < pb.text
		end
	end
	return #ra < #rb
end

return M
