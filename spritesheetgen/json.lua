--- Strict JSON reader for Lua 5.1 to 5.5 and LuaJIT. No dependencies.
--- Objects become tables with string keys, arrays become Lua sequences, `null` becomes `json.null`.
--- `json.keys(object)` lists an object's keys in document order (sorted for tables it did not decode).
local errx = require "spritesheetgen.error"

local json = {}

local array_mt = {}
local order = setmetatable({}, { __mode = "k" })

json.null = setmetatable({}, { __tostring = function() return "null" end })

local byte, sub, find, char, tonumber, floor, concat =
	string.byte, string.sub, string.find, string.char, tonumber, math.floor, table.concat

local MAX_DEPTH = 200

local escapes = { [34] = '"', [92] = "\\", [47] = "/", [98] = "\b", [102] = "\f", [110] = "\n", [114] = "\r", [116] = "\t" }

local function digit(s, i)
	local c = byte(s, i)
	return c ~= nil and c >= 48 and c <= 57
end

local function utf8(cp)
	if cp < 0x80 then return char(cp) end
	if cp < 0x800 then return char(0xC0 + floor(cp / 0x40), 0x80 + cp % 0x40) end
	if cp < 0x10000 then
		return char(0xE0 + floor(cp / 0x1000), 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
	end
	return char(0xF0 + floor(cp / 0x40000), 0x80 + floor(cp / 0x1000) % 0x40, 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local P = {}
P.__index = P

--- Throws `Invalid JSON: <what> at line L, column C`.
function P:fail(what, pos)
	pos = pos or self.pos
	local line, last, from = 1, 0, 1
	while true do
		local nl = find(self.s, "\n", from, true)
		if not nl or nl >= pos then break end
		line, last, from = line + 1, nl, nl + 1
	end
	errx.throw("invalid-json", nil, ("Invalid JSON: %s at line %d, column %d"):format(what, line, pos - last))
end

function P:ws()
	local _, e = find(self.s, "^[ \t\r\n]*", self.pos)
	self.pos = e + 1
end

function P:string()
	local s = self.s
	local i = self.pos + 1
	local buf
	while true do
		local j = find(s, '[%c"\\]', i)
		if not j then
			self.pos = #s + 1
			self:fail("unterminated string")
		end
		local c = byte(s, j)
		if c == 34 then
			local piece = sub(s, i, j - 1)
			self.pos = j + 1
			if buf then
				buf[#buf + 1] = piece
				return concat(buf)
			end
			return piece
		end
		if c < 32 then self:fail("unescaped control character in a string", j) end
		local n = byte(s, j + 1)
		local rep
		if n == 117 then -- u
			local hex = sub(s, j + 2, j + 5)
			if not find(hex, "^%x%x%x%x$") then self:fail("invalid \\u escape", j) end
			local cp = tonumber(hex, 16)
			local after = j + 6
			if cp >= 0xD800 and cp <= 0xDBFF and sub(s, after, after + 1) == "\\u" then
				local lo = tonumber(sub(s, after + 2, after + 5), 16)
				if lo and lo >= 0xDC00 and lo <= 0xDFFF then
					cp, after = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00), after + 6
				end
			end
			if cp >= 0xD800 and cp <= 0xDFFF then self:fail("unpaired surrogate", j) end
			rep, self.pos = utf8(cp), after
		else
			rep = escapes[n]
			if not rep then self:fail(n and "invalid escape" or "unterminated escape", j) end
			self.pos = j + 2
		end
		buf = buf or {}
		local piece = sub(s, i, j - 1)
		if piece ~= "" then buf[#buf + 1] = piece end
		buf[#buf + 1] = rep
		i = self.pos
	end
end

function P:number()
	local s, pos = self.s, self.pos
	local i = pos
	if byte(s, i) == 45 then i = i + 1 end
	local c = byte(s, i)
	if c == 48 then
		i = i + 1
		if digit(s, i) then self:fail("leading zero in a number", pos) end
	elseif c and c >= 49 and c <= 57 then
		repeat
			i = i + 1
		until not digit(s, i)
	else
		self:fail("invalid number", pos)
	end
	if byte(s, i) == 46 then
		i = i + 1
		if not digit(s, i) then self:fail("a digit must follow the decimal point", i) end
		repeat
			i = i + 1
		until not digit(s, i)
	end
	local e = byte(s, i)
	if e == 101 or e == 69 then
		i = i + 1
		if byte(s, i) == 43 or byte(s, i) == 45 then i = i + 1 end
		if not digit(s, i) then self:fail("a digit must follow the exponent sign", i) end
		repeat
			i = i + 1
		until not digit(s, i)
	end
	local n = tonumber(sub(s, pos, i - 1))
	if not n or n ~= n or n == math.huge or n == -math.huge then self:fail("number is out of range", pos) end
	self.pos = i
	return n
end

function P:literal(word, value)
	if sub(self.s, self.pos, self.pos + #word - 1) ~= word then self:fail("unexpected token") end
	self.pos = self.pos + #word
	return value
end

function P:value(depth)
	if depth > MAX_DEPTH then self:fail("nesting deeper than " .. MAX_DEPTH .. " levels") end
	local c = byte(self.s, self.pos)
	if c == 123 then return self:object(depth) end
	if c == 91 then return self:array(depth) end
	if c == 34 then return self:string() end
	if c == 116 then return self:literal("true", true) end
	if c == 102 then return self:literal("false", false) end
	if c == 110 then return self:literal("null", json.null) end
	if c == 45 or digit(self.s, self.pos) then return self:number() end
	self:fail(c and "unexpected character" or "unexpected end of input")
end

function P:object(depth)
	local t = {}
	self.pos = self.pos + 1
	self:ws()
	if byte(self.s, self.pos) == 125 then
		self.pos = self.pos + 1
		return t
	end
	local keys = {}
	while true do
		if byte(self.s, self.pos) ~= 34 then self:fail("expected a string key") end
		local k = self:string()
		self:ws()
		if byte(self.s, self.pos) ~= 58 then self:fail("expected ':'") end
		self.pos = self.pos + 1
		self:ws()
		if t[k] == nil then keys[#keys + 1] = k end
		t[k] = self:value(depth + 1)
		self:ws()
		local c = byte(self.s, self.pos)
		if c == 44 then
			self.pos = self.pos + 1
			self:ws()
		elseif c == 125 then
			self.pos = self.pos + 1
			order[t] = keys
			return t
		else
			self:fail("expected ',' or '}'")
		end
	end
end

function P:array(depth)
	local t = setmetatable({}, array_mt)
	local n = 0
	self.pos = self.pos + 1
	self:ws()
	if byte(self.s, self.pos) == 93 then
		self.pos = self.pos + 1
		return t
	end
	while true do
		n = n + 1
		t[n] = self:value(depth + 1)
		self:ws()
		local c = byte(self.s, self.pos)
		if c == 44 then
			self.pos = self.pos + 1
			self:ws()
		elseif c == 93 then
			self.pos = self.pos + 1
			return t
		else
			self:fail("expected ',' or ']'")
		end
	end
end

--- True for arrays the reader decoded, and for plain tables that hold a sequence (a table with `[1]`).
function json.isArray(value)
	if type(value) ~= "table" then return false end
	return getmetatable(value) == array_mt or value[1] ~= nil
end

function json.decode(text)
	if type(text) ~= "string" then
		errx.throw("invalid-json", nil, "Invalid JSON: expected a string, got " .. type(text))
	end
	local s = text
	if sub(s, 1, 3) == "\239\187\191" then s = sub(s, 4) end -- UTF-8 byte order mark
	local p = setmetatable({ s = s, pos = 1 }, P)
	p:ws()
	if p.pos > #s then p:fail("empty input") end
	local value = p:value(0)
	p:ws()
	if p.pos <= #s then p:fail("trailing content") end
	return value
end

function json.keys(object)
	local keys = order[object]
	if keys then return keys end
	keys = {}
	for k in pairs(object) do
		if type(k) == "string" then keys[#keys + 1] = k end
	end
	table.sort(keys)
	return keys
end

return json
