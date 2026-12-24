# Changelog

All notable changes to this library are documented here. The format follows Keep a Changelog and the versioning follows SemVer.

## 1.0.1 — 2026-12-24

No change to the library.

### Fixed
- CI: the macOS jobs never ran on 1.0.0. They asked Homebrew for `lua5.4`, an apt name (the formula is `lua@5.4`), and on two days no macOS runner picked them up before GitHub cancelled them after 15 to 20 minutes in the queue. CI now runs on Ubuntu only (Lua 5.1, 5.3, 5.4 and LuaJIT, plus LÖVE 11.5 under xvfb), which is where every run of 1.0.0 passed; `actions/checkout` is v5.

## 1.0.0 — 2026-12-23

### Added
- `spritesheetgen`: pure-Lua reader for TexturePacker JSON (hash and array), Aseprite JSON (`meta.frameTags`), single-image Phaser multi-atlas JSON, SpriteSheetGen `export.json` and uniform grids. Validates its input and throws a `SpriteSheetError` whose message names the failing value.
- Rotated frames follow TexturePacker's own semantics: the JSON describes them upright (`frame.w`/`h` are the sprite's size) and they lie on their side in the sheet, taking up `h × w`.
- `Player`: a frame clock with no drawing in it, driven by `update(dt)`; per-frame durations or a frame rate, looping or one-off.
- `spritesheetgen.love`: one `Quad` per frame, `sheet:draw(name, x, y, ...)` with the parameters of `love.graphics.draw`, and `sheet:animation(name)`.
- A console test suite (no test framework) for Lua 5.1 to 5.5 and LuaJIT, and a run inside the real engine that checks drawn pixels.
