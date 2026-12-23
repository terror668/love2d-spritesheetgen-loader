return function(t, fixtures)
	local S = require "spritesheetgen"

	t.test("grid: cuts cells row by row with zero-padded names and derives the sheet size", function()
		local s = S.parseGrid({ columns = 4, rows = 3, frameCount = 6, cellWidth = 16, cellHeight = 20, spacing = 2, offset = 1, framePrefix = "slime_", animationName = "idle", frameRate = 12 })
		t.eq(s.meta, { image = "sheet.png", size = { w = 1 * 2 + 4 * 16 + 3 * 2, h = 1 * 2 + 3 * 20 + 2 * 2 } })
		t.eq(#s.frames, 6)
		t.eq(s.frames[1].frame, { x = 1, y = 1, w = 16, h = 20 })
		t.eq(s.frames[2].frame, { x = 19, y = 1, w = 16, h = 20 })
		t.eq(s.frames[6].name, "slime_05")
		t.eq(s.frames[6].frame, { x = 19, y = 23, w = 16, h = 20 })
		t.eq(s.frames[5].trimmed, false)
		t.eq(s.animations, { { name = "idle", frames = { "slime_00", "slime_01", "slime_02", "slime_03", "slime_04", "slime_05" }, frameRate = 12, loop = true } })
	end)

	t.test("grid: derives the cell size from the sheet size and pads indexes for long sheets", function()
		local s = S.parseGrid({ columns = 12, rows = 2, size = { w = 130, h = 40 }, frameCount = 11, pivot = { x = 0.5, y = 1 } })
		t.eq(s.frames[1].frame, { x = 0, y = 0, w = 10, h = 20 })
		t.eq(s.frames[1].name, "frame_00")
		t.eq(s.frames[11].name, "frame_10")
		t.eq(s.frames[11].pivot, { x = 0.5, y = 1 })
		t.eq(s.meta.size, { w = 130, h = 40 })
	end)

	t.test("grid: rejects grids that cannot exist, naming the option", function()
		local bad = {
			{ { columns = 0 }, "columns: must be a number ≥ 1, got 0" },
			{ { columns = 4, cellWidth = 10 }, "cellWidth and cellHeight must be given together" },
			{ { columns = 4, rows = 2 }, "Give either the cell size (cellWidth and cellHeight) or the sheet size" },
			{ { columns = 4, rows = 2, cellWidth = 10, cellHeight = 10, frameCount = 9 }, "frameCount (9) exceeds the 4×2 grid (8 cells)" },
			{ { columns = 4, cellWidth = 10, cellHeight = 10, size = { w = 39, h = 10 } }, "does not fit inside the 39×10 sheet" },
			{ { columns = 4, size = { w = 3, h = 10 } }, "No room for 4×1 cells of at least 1px inside 3×10" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, spacing = -1 }, "spacing: must be a number ≥ 0, got -1" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, frameRate = 0 }, "frameRate: must be a number > 0, got 0" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, loop = "yes" }, 'loop: must be a boolean, got "yes"' },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, animationName = "" }, "animationName: must be a non-empty string, got" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, image = "" }, "image: must be a non-empty string, got" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, pivot = { x = 0 / 0, y = 0 } }, "pivot.x: must be a finite number" },
			{ { columns = 4, cellWidth = 8, cellHeight = 8, spacing = { x = 1, y = 3.5 } }, "spacing.y: must be an integer ≥ 0, got 3.5" },
		}
		for _, case in ipairs(bad) do
			t.throws("invalid-option", case[2], function()
				S.parseGrid(case[1])
			end)
		end
	end)

	t.test("export.json: a uniform grid named after the animation", function()
		local walk = S.parse(fixtures("export-walk.json"))
		local expected = {}
		for i = 0, 7 do
			expected[i + 1] = ("knight_walk_%02d"):format(i)
		end
		t.eq(walk.meta, { image = "sheet.png", size = { w = 128, h = 20 } })
		local got = {}
		for i = 1, #walk.frames do
			got[i] = walk.frames[i].name
		end
		t.eq(got, expected)
		t.eq(walk.frames[4].frame, { x = 48, y = 0, w = 16, h = 20 })
		t.no(walk.frames[4].pivot)
		t.eq(walk.animations, { { name = "knight_walk", frames = expected, frameRate = 10, loop = true } })
	end)

	t.test("export.json: settings.ends is a move that plays once; options add image, pivot and rate", function()
		local attack = S.parse(fixtures("export-attack.json"))
		t.eq(attack.animations[1].name, "knight_attack")
		t.eq(attack.animations[1].frameRate, 10)
		t.eq(attack.animations[1].loop, false)
		t.eq(attack.frames[6].frame, { x = 16, y = 20, w = 16, h = 20 })
		t.eq(attack.meta.size, { w = 64, h = 40 })
		local o = S.parseExport(fixtures("export-attack.json"), { image = "a.png", pivot = { x = 0.5, y = 1 }, frameRate = 30, loop = true })
		t.eq(o.meta.image, "a.png")
		t.eq(o.frames[1].pivot, { x = 0.5, y = 1 })
		t.eq(o.animations[1].frameRate, 30)
		t.eq(o.animations[1].loop, true)
		t.eq(#o.animations[1].frames, 8)
	end)

	t.test("export.json: its mistakes are sheet errors", function()
		local wide = fixtures("export-walk.json")
		wide.frameCount = 99
		t.throws("invalid-sheet", "frameCount (99) exceeds the 8×1 grid (8 cells)", function()
			S.parse(wide)
		end)
		local narrow = fixtures("export-walk.json")
		narrow.width = 64
		t.throws("invalid-sheet", "does not fit inside the 64×20 sheet", function()
			S.parse(narrow)
		end)
		local slow = fixtures("export-walk.json")
		slow.fps = 0
		t.throws("invalid-sheet", "fps: must be a number > 0, got 0", function()
			S.parseExport(slow)
		end)
		t.throws("unknown-format", "Not a SpriteSheetGen export.json", function()
			S.parseExport(fixtures("texturepacker-array.json"))
		end)
	end)
end
