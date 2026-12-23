return function(t, fixtures)
	local json = require "spritesheetgen.json"
	local C = require "spritesheetgen.check"

	t.test("json: decodes scalars, escapes and surrogate pairs", function()
		local v = json.decode([==[{"s":"a\"b\\\/\b\f\n\r\t\u00e9\ud83d\ude00","t":true,"f":false,"n":null,"e":[],"o":{}}]==])
		t.eq(v.s, 'a"b\\/\b\f\n\r\t\195\169\240\159\152\128')
		t.eq(v.t, true)
		t.eq(v.f, false)
		t.eq(v.n, json.null)
		t.ok(json.isArray(v.e))
		t.no(json.isArray(v.o))
		t.eq(tostring(json.null), "null")
	end)

	t.test("json: numbers keep their shape on every Lua version", function()
		local v = json.decode("[0, 73, 1.5, -12, 1e3, 2.5E-2, 12345678901234567890]")
		t.eq(v[1], 0)
		t.eq(v[2], 73)
		t.eq(v[3], 1.5)
		t.eq(v[4], -12)
		t.eq(v[5], 1000)
		t.eq(v[6], 0.025)
		t.eq(v[7], 12345678901234567890)
		t.eq(C.numtext(17), "17")
		t.eq(C.numtext(1.5), "1.5")
		t.eq(C.numtext(-3), "-3")
		t.eq(C.numtext(0), "0")
	end)

	t.test("json: keeps an object's key order and reports it through keys()", function()
		local v = json.decode('{"z":1,"a":2,"m":3}')
		t.eq(json.keys(v), { "z", "a", "m" })
		t.eq(json.keys({ b = 1, a = 2 }), { "a", "b" })
	end)

	t.test("json: the last duplicate key wins, a byte order mark is skipped, plain tables act as arrays", function()
		t.eq(json.decode('{"a":1,"a":{"b":2}}').a.b, 2)
		t.eq(json.decode("\239\187\191" .. "[1]")[1], 1)
		t.ok(json.isArray({ "x" }))
		t.no(json.isArray({}))
	end)

	t.test("json: says where the input goes wrong", function()
		local err = t.throws("invalid-json", nil, function()
			json.decode('{\n  "a": }')
		end)
		t.eq(err.message, "Invalid JSON: unexpected character at line 2, column 8")
		t.throws("invalid-json", "Invalid JSON: expected a string, got nil", function()
			json.decode(nil)
		end)
	end)

	local bad = {
		{ "{", "expected a string key" },
		{ "[1,]", "unexpected character" },
		{ "{'a':1}", "expected a string key" },
		{ "// comment\n1", "unexpected character" },
		{ "1 2", "trailing content" },
		{ "01", "leading zero in a number" },
		{ "-", "invalid number" },
		{ "1.", "a digit must follow the decimal point" },
		{ "1e", "a digit must follow the exponent sign" },
		{ '"' .. string.char(1) .. '"', "unescaped control character" },
		{ '"\\q"', "invalid escape" },
		{ '"\\ud800"', "unpaired surrogate" },
		{ '"abc', "unterminated string" },
		{ "", "empty input" },
		{ "1e400", "number is out of range" },
		{ "[", "unexpected end of input" },
		{ string.rep("[", 300) .. string.rep("]", 300), "nesting deeper than 200 levels" },
	}
	for _, case in ipairs(bad) do
		t.test("json: rejects " .. string.format("%q", case[1]), function()
			local err = t.throws("invalid-json", case[2], function()
				json.decode(case[1])
			end)
			t.ok(err.message:find("at line %d+, column %d+$"), "names the line and column")
			t.eq(err.code, "invalid-json")
			t.ok(require("spritesheetgen.error").is(err))
		end)
	end
end
