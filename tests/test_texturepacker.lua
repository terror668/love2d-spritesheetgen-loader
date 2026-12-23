local function names(list)
	local out = {}
	for i = 1, #list do
		out[i] = list[i].name
	end
	return out
end

return function(t, fixtures)
	local S = require "spritesheetgen"

	t.test("hash: frames keep source order, rects, trim, pivot and duration", function()
		local s = S.parseTexturePacker(fixtures("texturepacker-hash.json"))
		t.eq(names(s.frames), { "hero_idle.png", "hero_run_0.png", "hero_run_10.png", "hero_run_2.png" })
		local run = s.frames[2]
		t.eq(run.frame, { x = 32, y = 0, w = 28, h = 30 })
		t.eq(run.trimmed, true)
		t.eq(run.rotated, false)
		t.eq(run.spriteSourceSize, { x = 2, y = 2, w = 28, h = 30 })
		t.eq(run.sourceSize, { w = 32, h = 32 })
		t.eq(run.duration, 100)
		t.no(run.pivot)
		t.eq(s.frames[1].pivot, { x = 0.5, y = 1 })
		t.eq(s.meta, { image = "hero.png", size = { w = 128, h = 64 }, app = "TexturePacker", version = "7.6.0", format = "RGBA8888", scale = "1" })
	end)

	t.test("rotated frame: read upright, lying on its side in the sheet", function()
		local r = S.parseTexturePacker(fixtures("texturepacker-hash.json")).frames[3]
		t.eq(r.frame, { x = 60, y = 0, w = 30, h = 28 })
		t.eq(r.spriteSourceSize, { x = 1, y = 2, w = 28, h = 30 })
		t.eq(r.sourceSize, { w = 32, h = 32 })
	end)

	t.test("a real TexturePacker export with rotated frames parses", function()
		local s = S.parse(fixtures("texturepacker-rotated.json"))
		t.eq(#s.frames, 10)
		t.eq(s.frames[1], {
			name = "0.png",
			frame = { x = 740, y = 1071, w = 89, h = 73 },
			rotated = true,
			trimmed = true,
			spriteSourceSize = { x = 13, y = 6, w = 73, h = 89 },
			sourceSize = { w = 100, h = 100 },
		})
		t.eq(s.frames[5], {
			name = "errormeterbar.png",
			frame = { x = 331, y = 1262, w = 300, h = 8 },
			rotated = true,
			trimmed = false,
			spriteSourceSize = { x = 0, y = 0, w = 8, h = 300 },
			sourceSize = { w = 8, h = 300 },
		})
		t.eq(s.frames[7].frame, { x = 1721, y = 1167, w = 69, h = 88 })
		t.eq(s.meta, {
			image = "assets/img/sprites.png",
			size = { w = 1896, h = 1279 },
			app = "https://www.codeandweb.com/texturepacker",
			version = "1.0",
			format = "RGBA8888",
			scale = "1",
		})
		t.eq(s.animations, { { name = "score", frames = { "score-0.png" }, frameRate = 10, loop = true } })
	end)

	t.test("rotated frames are measured against the sheet as they lie in it", function()
		local shorter = fixtures("texturepacker-rotated.json")
		shorter.meta.size.h = 1269
		t.throws("invalid-sheet", 'Frame "errormeterbar.png" extends outside the 1896×1269 sheet', function()
			S.parse(shorter)
		end)
		local narrower = fixtures("texturepacker-rotated.json")
		narrower.meta.size.w = 630
		t.throws("invalid-sheet", 'Frame "0.png" extends outside the 630×1279 sheet', function()
			S.parse(narrower)
		end)
	end)

	t.test("spriteSourceSize must be the upright frame", function()
		local swapped = fixtures("texturepacker-rotated.json")
		swapped.frames["0.png"].spriteSourceSize = { x = 13, y = 6, w = 89, h = 73 }
		t.throws("invalid-sheet", "spriteSourceSize (89×73) must match the frame (73×89, as TexturePacker writes a rotated frame: upright)", function()
			S.parse(swapped)
		end)
	end)

	t.test("array: filenames, anchor as pivot, animations in order", function()
		local s = S.parseTexturePacker(fixtures("texturepacker-array.json"))
		t.eq(names(s.frames), { "hero_idle.png", "hero_run_0.png", "hero_run_1.png" })
		t.eq(s.frames[1], {
			name = "hero_idle.png",
			frame = { x = 0, y = 0, w = 32, h = 32 },
			rotated = false,
			trimmed = false,
			spriteSourceSize = { x = 0, y = 0, w = 32, h = 32 },
			sourceSize = { w = 32, h = 32 },
			pivot = { x = 0.5, y = 1 },
		})
		t.eq(s.frames[2].spriteSourceSize, { x = 2, y = 2, w = 28, h = 30 })
		t.eq(s.frames[3].frame, { x = 60, y = 0, w = 30, h = 28 })
		t.eq(s.animations, {
			{ name = "run", frames = { "hero_run_0.png", "hero_run_1.png" }, frameRate = 10, loop = true },
			{ name = "idle", frames = { "hero_idle.png" }, frameRate = 10, loop = true },
		})
	end)

	t.test("Aseprite: frameTags forward, ping-pong and reverse, with per-frame durations", function()
		local s = S.parseTexturePacker(fixtures("aseprite.json"))
		local durations = {}
		for i = 1, #s.frames do
			durations[i] = s.frames[i].duration
		end
		t.eq(durations, { 100, 50, 100, 100 })
		t.eq(s.animations[1], { name = "walk", frames = { "0", "1", "2" }, frameRate = 3000 / 250, loop = true })
		t.eq(s.animations[2].frames, { "0", "1", "2", "1" })
		t.eq(s.animations[3].frames, { "3", "2", "1" })
		t.eq(s.animations[3].frameRate, 12) -- frames 1, 2 and 3: 50 + 100 + 100 ms
	end)

	t.test("meta.frameRate and meta.loop are read; options win", function()
		local s = S.parseTexturePacker(fixtures("texturepacker-hash.json"))
		t.eq(s.animations[1].frameRate, 12)
		t.eq(s.animations[1].loop, false)
		local o = S.parseTexturePacker(fixtures("texturepacker-hash.json"), { frameRate = 24, loop = true, pivot = { x = 0.5, y = 1 } })
		t.eq(o.animations[1].frameRate, 24)
		t.eq(o.animations[1].loop, true)
		t.eq(o.frames[2].pivot, { x = 0.5, y = 1 })
	end)

	t.test("default animation, its name, natural sort and options.image", function()
		local text = '{"frames":[{"filename":"b_10","frame":{"x":0,"y":0,"w":8,"h":8}},{"filename":"b_2","frame":{"x":0,"y":0,"w":8,"h":8}},{"filename":"a","frame":{"x":0,"y":0,"w":8,"h":8}}],"meta":{"image":"x.png"}}'
		t.eq(S.parseTexturePacker(text).animations, { { name = "default", frames = { "b_10", "b_2", "a" }, frameRate = 10, loop = true } })
		t.eq(S.parseTexturePacker(text, { sortFrames = true }).animations[1].frames, { "a", "b_2", "b_10" })
		local o = S.parseTexturePacker(text, { defaultAnimationName = "all", frameRate = 24, loop = false, image = "y.png" })
		t.eq(o.animations[1], { name = "all", frames = { "b_10", "b_2", "a" }, frameRate = 24, loop = false })
		t.eq(o.meta.image, "y.png")
		t.eq(S.compareFrameNames("walk_10", "walk_9"), false)
		t.eq(S.compareFrameNames("walk_9", "walk_10"), true)
		t.eq(S.compareFrameNames("walk_10", "walk_10"), false)
	end)

	t.test("errors name the frame, animation or option that is wrong", function()
		local one = '{"frame":{"x":0,"y":0,"w":8,"h":8}}'
		t.throws("invalid-sheet", '"frames" is empty', function()
			S.parseTexturePacker('{"frames":{}}')
		end)
		t.throws("invalid-sheet", '"frames" must be an object (JSON hash) or an array (JSON array) of frames, got 3.', function()
			S.parseTexturePacker('{"frames":3}')
		end)
		t.throws("invalid-sheet", 'frame "a".frame.w: must be a number ≥ 1, got 0', function()
			S.parseTexturePacker('{"frames":{"a":{"frame":{"x":0,"y":0,"w":0,"h":8}}}}')
		end)
		t.throws("invalid-sheet", 'Duplicate frame name "a"', function()
			S.parseTexturePacker('{"frames":[{"filename":"a","frame":{"x":0,"y":0,"w":8,"h":8}},{"filename":"a","frame":{"x":8,"y":0,"w":8,"h":8}}],"meta":{"image":"x.png"}}')
		end)
		t.throws("invalid-sheet", 'Animation "walk" references unknown frame "zzz"', function()
			S.parseTexturePacker('{"frames":{"a":' .. one .. '},"animations":{"walk":["a","zzz"]},"meta":{"image":"x.png"}}')
		end)
		t.throws("invalid-sheet", "animations.walk: must list at least one frame", function()
			S.parseTexturePacker('{"frames":{"a":' .. one .. '},"animations":{"walk":[]},"meta":{"image":"x.png"}}')
		end)
		t.throws("invalid-sheet", 'animations.walk: must be an array, got "a"', function()
			S.parseTexturePacker('{"frames":{"a":' .. one .. '},"animations":{"walk":"a"},"meta":{"image":"x.png"}}')
		end)
		t.throws("invalid-sheet", "does not name its image", function()
			S.parseTexturePacker('{"frames":{"a":' .. one .. "}}")
		end)
		t.throws("invalid-sheet", "meta.frameRate: must be a number > 0, got 0", function()
			S.parseTexturePacker('{"frames":{"a":' .. one .. '},"meta":{"image":"x.png","frameRate":0}}')
		end)
		t.throws("invalid-sheet", "spriteSourceSize (6×8) must match the frame (8×8)", function()
			S.parseTexturePacker('{"frames":{"a":{"frame":{"x":0,"y":0,"w":8,"h":8},"trimmed":true,"spriteSourceSize":{"x":0,"y":0,"w":6,"h":8},"sourceSize":{"w":8,"h":8}}}}')
		end)
		t.throws("invalid-sheet", "does not fit inside sourceSize (8×8)", function()
			S.parseTexturePacker('{"frames":{"a":{"frame":{"x":0,"y":0,"w":8,"h":8},"trimmed":true,"spriteSourceSize":{"x":4,"y":0,"w":8,"h":8},"sourceSize":{"w":8,"h":8}}}}')
		end)
		t.throws("invalid-sheet", 'Only single-image atlases are supported; "textures" has 2 entries', function()
			S.parseTexturePacker('{"textures":[1,2]}')
		end)
		local tags = '{"frames":{"a":' .. one .. '},"meta":{"image":"s.png","frameTags":[%s]}}'
		t.throws("invalid-sheet", "must cover existing frames (from 1 to 9 of 1)", function()
			S.parseTexturePacker(tags:format('{"name":"x","from":1,"to":9}'))
		end)
		t.throws("invalid-sheet", 'direction: must be "forward", "reverse" or "pingpong", got "sideways"', function()
			S.parseTexturePacker(tags:format('{"name":"x","from":0,"to":0,"direction":"sideways"}'))
		end)
		t.throws("invalid-sheet", "frame name: must be a non-empty string, got nil", function()
			S.parseTexturePacker('{"frames":[' .. one .. "]}")
		end)
		t.throws("invalid-option", "options.frameRate: must be a number > 0, got -1", function()
			S.parseTexturePacker(fixtures("texturepacker-hash.json"), { frameRate = -1 })
		end)
		t.throws("invalid-option", 'options.pivot.x: must be a finite number, got "center"', function()
			S.parseTexturePacker(fixtures("texturepacker-hash.json"), { pivot = { x = "center", y = 0 } })
		end)
		t.throws("invalid-option", 'options.loop: must be a boolean, got "yes"', function()
			S.parseTexturePacker(fixtures("texturepacker-hash.json"), { loop = "yes" })
		end)
	end)

	t.test("single-texture multi-atlas JSON, as a table or as text", function()
		local s = S.parse(fixtures("multiatlas.json"))
		t.eq(s.meta, { image = "hero.png", size = { w = 128, h = 64 }, app = "TexturePacker", version = "7.0.0", format = "RGBA8888", scale = "1" })
		t.eq(s.frames[1], {
			name = "hero_idle.png",
			frame = { x = 0, y = 0, w = 32, h = 32 },
			rotated = false,
			trimmed = false,
			spriteSourceSize = { x = 0, y = 0, w = 32, h = 32 },
			sourceSize = { w = 32, h = 32 },
			pivot = { x = 0.5, y = 1 },
		})
		t.eq(S.parseTexturePacker(fixtures.text("multiatlas.json")).frames, s.frames)
	end)

	t.test("parse detects the format or says why not; frame() and animation() look names up", function()
		t.eq(#S.parse(fixtures.text("texturepacker-array.json")).frames, 3)
		t.throws("unknown-format", "Unrecognised sprite sheet JSON", function()
			S.parse('{"hello":"world"}')
		end)
		t.throws("invalid-json", "Invalid JSON", function()
			S.parse("{nope")
		end)
		t.throws("invalid-json", "must be an object, got an array", function()
			S.parse("[1, 2]")
		end)
		local s = S.parse(fixtures("texturepacker-array.json"))
		t.eq(S.frame(s, "hero_run_0.png").trimmed, true)
		t.no(S.frame(s, "nope"))
		t.eq(S.animation(s, "idle").frames, { "hero_idle.png" })
		t.no(S.animation(s, "nope"))
	end)
end
