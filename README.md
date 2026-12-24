# love2d-spritesheetgen-loader

Sprite sheet loader for [LÖVE](https://love2d.org/): it reads the PNG + JSON exports of [SpriteSheetGen](https://spritesheetgen.com/) (its [sheet maker](https://spritesheetgen.com/sprite-sheet-maker/) writes them), and just as well any TexturePacker or Aseprite atlas, and turns them into `Quad`s and an animation player. Pure Lua, no dependencies; runs on Lua 5.1 to 5.5 and LuaJIT, which is what LÖVE 11.5 uses.

- Reads **TexturePacker JSON** (hash and array), **Aseprite JSON** (hash with `meta.frameTags`), single-image **Phaser multi-atlas JSON**, a **SpriteSheetGen `export.json`**, or a **uniform grid** you describe in code.
- **`spritesheetgen`** is pure Lua and never touches `love`, the file system or the network: it parses and validates into plain tables, and `Player` is a frame clock you drive with `update(dt)`.
- **`spritesheetgen.love`** builds one `Quad` per frame, draws with the parameters of `love.graphics.draw`, and plays animations. Rotated and trimmed frames are drawn upright and in place.

## Install

Copy the `spritesheetgen/` folder and the one-line `spritesheetgen.lua` next to your `main.lua` (LÖVE's `require` looks for `name.lua`, the file forwards to the folder). There is nothing to install and no luarocks package; outside LÖVE, `package.path` with `?/init.lua` finds the folder on its own.

## Use

```lua
local SS = require "spritesheetgen.love"

local sheet, walk

function love.load()
	-- hero.json: TexturePacker, Aseprite or SpriteSheetGen JSON
	sheet = SS.loadFiles("hero.png", "hero.json")
	sheet.image:setFilter("nearest", "nearest") -- for pixel art
	walk = sheet:animation("walk")
end

function love.update(dt)
	walk:update(dt)
end

function love.draw()
	walk:draw(320, 180)                      -- same parameters as love.graphics.draw(image, quad, x, y, ...)
	sheet:draw("hero_idle.png", 100, 100)    -- one frame by name
end
```

Only have `export.json` and the PNG? `SS.load` detects the format. A raw grid PNG needs its layout:

```lua
local core = require "spritesheetgen"
local sheet = SS.new(image, core.parseGrid({ columns = 8, rows = 2, cellWidth = 32, cellHeight = 32, frameRate = 12 }))
```

`examples/` is a complete four-frame animation: `love examples`.

## What maps to what

| Source | Frame names | Animation | Timing | Pivot |
| --- | --- | --- | --- | --- |
| TexturePacker hash / array | `filename` (or the hash key) | `animations` block, else one `default` animation over every frame | per-frame `duration` in ms, else `frameRate` (default 10) | `pivot` or `anchor` |
| Aseprite JSON | hash key | `meta.frameTags` (`forward`, `reverse`, `pingpong`) | per-frame `duration` | none |
| SpriteSheetGen `export.json` | `<animationName>_00…` | `animationName` | `fps` | none (`{ pivot }` option) |
| `parseGrid()` | `<framePrefix>00…` | `animationName` | `frameRate` | `pivot` option |

- **Rotated frames.** TexturePacker describes a `rotated: true` frame upright: its `frame.w`/`h` are the sprite's own size, and in the sheet it lies on its side, taking up `h × w`. A parsed frame carries that on-its-side rectangle, and `sheet:draw()` turns the frame back. The tests check the drawn pixels in the real engine.
- **Origins.** `sheet:draw` takes its origin in the pixels of the *untrimmed* sprite, from its top-left; left out, it is the frame's pivot, else the top-left. (`love.graphics.draw` itself counts from the corner of the quad, which for a trimmed frame is not the sprite's corner.)
- **Looping.** A looping animation wraps; one that plays once (`export.json` with `settings.ends: true`, TexturePacker with `loop: false`) stops on its last frame with `done = true`.
- Bad input throws a `SpriteSheetError`: `code` (`invalid-json`, `unknown-format`, `invalid-sheet`, `invalid-option`), `path`, and a `message` that names the failing value (`frame "0.png".frame.w: must be a number ≥ 1, got 0`). Catch it with `pcall`; `spritesheetgen.error.is(err)` tells it from other errors.

## API

```lua
spritesheetgen.parse(source, options)              -- detects the format; JSON text or a decoded table
spritesheetgen.parseTexturePacker(source, options) -- { frameRate?, loop?, image?, pivot?, defaultAnimationName?, sortFrames? }
spritesheetgen.parseExport(source, options)        -- SpriteSheetGen export.json
spritesheetgen.parseGrid({ columns, rows?, frameCount?, spacing?, offset?, cellWidth?, cellHeight?, size?, image?,
                           framePrefix?, animationName?, frameRate?, loop?, pivot? })
spritesheetgen.frame(sheet, name) / spritesheetgen.animation(sheet, name)
spritesheetgen.Player.new(sheet, "walk")           -- :update(dt)  :seek(seconds)  :reset()  .frameName  .index  .done

spritesheetgen.love.new(image, sheet)              -- image: a love.Image you loaded yourself
spritesheetgen.love.load(path, source, options)    -- loads the image and parses source (JSON text or a table)
spritesheetgen.love.loadFiles(path, jsonPath, options) -- reads the JSON with love.filesystem, then the same
sheet:quad(name)  sheet:frame(name)
sheet:draw(name, x, y, r?, sx?, sy?, ox?, oy?, kx?, ky?)
sheet:animation(name)                              -- :update(dt)  :seek(t)  :reset()  :draw(x, y, ...)  .frameName  .index  .done
```

A parsed sheet is `{ meta, frames, animations }`: frames carry `name`, `frame` (x, y, w, h: as the frame lies in the sheet), `rotated`, `trimmed`, `spriteSourceSize`, `sourceSize` and, when the source has them, `pivot` and `duration`; animations carry `name`, `frames` (names in playback order), `frameRate` and `loop`.

## Tests

```sh
lua tests/run.lua        # the suite: Lua 5.1, 5.3, 5.4, 5.5 and LuaJIT
love tests/love          # draws every kind of frame in the real engine and checks where its pixels land
```

GitHub Actions runs the suite on Ubuntu (Lua 5.1, 5.3, 5.4, LuaJIT), on macOS (Lua 5.4, 5.5, LuaJIT) and in LÖVE 11.5 under xvfb. `tests/fixtures/rotated.png` is written by `tests/fixtures/make_fixtures.py` (Python standard library only); the other fixtures are copied from the sibling loaders, among them ten frames of a real TexturePacker export with their numbers unchanged.

## Limits

- Single-image atlases only: a multi-atlas with several pages is rejected with a message that says so.
- Aseprite's `pingpong_reverse` direction is not accepted; the three others are.
- No polygon outlines, no nine-slice borders, no scale factors other than 1 (the numbers are passed through as written).
- `SS.load` reads the image through `love.graphics`, so call it where LÖVE allows graphics calls (`love.load` or later).

## License

[MIT](LICENSE)
