# cogwheel

A Spirograph — a toothed ring, a wheel rolling in mesh with it, and a pen in one
of the wheel's holes — as **two** FFGL plugins for Resolume Arena/Avenue (a
source, `Cogwheel`, and an effect, `Cogwheel Ink`) plus an OpenFX plugin for
Resolve. C++/GLSL, CMake MODULE → universal `.bundle` (macOS) + Windows `.dll`.
Public MIT repo.

Read `AGENTS.md` before changing the machine, the ink model or the presets.

## Commands (CMake)
- Configure: `cmake -B build -DCMAKE_BUILD_TYPE=Release`
- Fast dev build: add `-DCMAKE_OSX_ARCHITECTURES=arm64 -DBUILD_OFX=OFF`
- Build: `cmake --build build`
- Install both bundles to Resolume: `cmake --install build`
- Render a frame offline: `./build/cgtest --out /tmp/f.png --frames 600`
- A factory preset: `./build/cgtest --out /tmp/f.png --preset 3`
- The effect over a test clip: `./build/cgtest --out /tmp/f.png --effect`
- Contact sheet of every preset: `./build/cgtest --contact /tmp/sheet.png --frames 900`
- List parameters, with what each currently means: `./build/cgtest --list`
- Set anything by name: `--set "Wheel Teeth=32" --set "Creep=0.5"`
- The project video's frames: `./build/cgtest --sequence DIR --script tools/video.cues
  --size 1920x1080 --seconds 62 --fps 30`

## OpenFX build
Built by default; copy `build/Cogwheel.ofx.bundle` to `/Library/OFX/Plugins`.
Disable with `-DBUILD_OFX=OFF`.

## Verify
- Everything: `tools/verify.sh` (fresh universal build + every check, 46 of them,
  ~35 s; the Arena preset XML half is skipped without the stoatworks-backend checkout)
- `cgtest --all` runs the harness's 19 checks in one process, with a summary
- The gear arithmetic, and the pen coming home: `./build/cgtest --closure`
- Total ink is independent of Detail: `./build/cgtest --detail`
- The drawing is independent of frame rate: `./build/cgtest --rate`
- Two pens crossing MULTIPLY: `./build/cgtest --beer`
- The closing frame's last stroke settles with its own figure: `./build/cgtest --settle`
- An opaque pen hides and a lifting pen takes ink off, exactly: `./build/cgtest --blend`
- Under Keep Going a closure is not an event: `./build/cgtest --keepgoing`
- Unless Faded lets the fade decide whether a figure closes: `./build/cgtest --unlessfaded`
- The defaults keep drawing, a true mesh stops: `./build/cgtest --liveness`
- Every preset draws something: `./build/cgtest --presets`
- The defaults ARE preset 1: `./build/cgtest --defaults`
- Presets survive every host behaviour: `./build/cgtest --hosts`
- A look survives Export XML, Load XML and the host: `./build/cgtest --config`
- The same drawing at every raster: `./build/cgtest --scale`
- A hostile machine leaves no NaN: `./build/cgtest --guard`
- Straight alpha out of the source, premultiplied through the effect, Paper from
  Clip only where the clip is: `./build/cgtest --alpha`
- The host's GL state handed back as found, InitGL included: `./build/cgtest --glstate`
- A constructor takes microseconds, the first in the process too: `./build/cgtest --construct`
- Drawn as Resolume draws it: `--repeat N` on any render draws every frame N times
  at the same SetTime. verify.sh renders seven cases (Classic Rosette, Slipping
  Gear, Wet Trail, Show the Gears, Sync=1, Fade by Figure closing, the effect with
  Paper from Clip) once and with `--repeat 3`, and requires the same bytes.
- No dead controls: `python3 tools/sweep.py` (`--size WxH`, `--jobs N`)
- Preset rows the right width and kind: `python3 tools/check_presets.py`
- The demo's shaders are the plugin's: `python3 demo/tools/check_shaders.py`
- The demo's port is the plugin's C++, to the bit: `bash demo/tools/crosscheck/crosscheck.sh`
- The demo's frames against cgtest's (by hand; Chrome and a built cgtest):
  `node demo/tools/crosscheck/frames.mjs --cgtest build/cgtest --port 8712`
- Resolume's preset menu is current: `python3 tools/arena_presets_table.py --check`,
  then the kit's `build . --check` (verify.sh runs both)

## Presets in Resolume's own menu
From 0.6.4 both plugins write eleven presets on first load in Arena or Avenue,
into `Documents/Resolume Arena/Presets/Sources/SW Cogwheel/` and
`.../Video Effects/SW Cogwheel Ink/`: the eight rows of `source/Presets.h`, plus
Spectrum Stack, Neon Petals and Gouache on Kraft from `presets/arena-extra.json`.
- Change a row in `Presets.h` or an extra, then:
  1. `python3 tools/arena_presets_table.py` regenerates `presets/arena.json` from
     `source/Presets.h` plus `presets/arena-extra.json`.
  2. `python3 ~/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py build .`
     writes `presets/arena/**.xml`, which CMake compiles in
     (`arena_presets_embed(cogwheel_core … CW01)`: one ledger for both plugins).
  3. Rebuild, install, restart Arena, then `arena_presets.py check .`: every
     preset listed, and each applies exactly what arena.json asks for.
  4. `tools/verify.sh` checks the two generated files are current.
- ☠️ **A factory row sets ONLY the Preset control** (`leave` holds the 33 columns).
  Writing the values as well failed in Arena 7.29: on a rendering layer Arena
  pushes the controls first and Preset last, the first one that differed dropped
  Cogwheel to Custom, and Arena never sent Preset (every row but the default came
  back Custom, with the right picture). The extras set Preset to Custom and write
  every control.
- `keep`: Sync, Seed, Unless Faded, Clear Paper, Ink from Clip, Paper from Clip,
  Centre X/Y, Gear Tint, Load XML, plus the source's Opacity, or Mix and Arena's
  Opacity on Cogwheel Ink.
- Arena keeps a control by NAME, and FFGL cuts a name at 16 characters: a rename
  resets saved compositions and presets, and a long name is stored cut.
- `source/ArenaPresets.{h,cpp}` and `cmake/ArenaPresets.cmake` are vendored from
  the kit: fix the master and re-run `resolume-presets/sync.sh`, never the copy.
  `installBundled` runs in the constructor (the SDK's prototype instance comes
  before Arena lists presets), once per process, only in Arena/Avenue; it never
  deletes, never overwrites a file it didn't write, and keeps its ledger in
  Application Support / %APPDATA%. `STOATWORKS_ARENA_PRESETS=off` stops it.
- The crosscheck builds without CMake, so it links
  `demo/tools/crosscheck/arena_presets_stub.cpp` for `installBundled`.
- In Arena 7.29 on macOS every one is listed and applies exactly what arena.json
  asks for (`arena_presets.py check`), and the contact sheet looked right. On
  Windows: in Resolume Arena 7.27.1 on software rendering, both plugins pass the fleet's Arena gate and all 22 presets are listed and recall exactly.

## Browser demo
- `demo/` is the page at https://cogwheel-demo.stoatworks-labs.com (Cloudflare Worker
  `cogwheel-demo`, a ROUTE on a proxied AAAA 100:: record -- the zone's custom domains
  are full; deleting the record takes the page dark with a green deploy). `deploy.yml`
  redeploys it on a push to main; by hand: `cf-run npx wrangler deploy`.
- `demo/shaders.js` is GENERATED: after changing `source/render/Shaders.cpp` run
  `python3 demo/tools/check_shaders.py --write`; verify.sh fails on drift, on a new piece
  the check does not list, and on a change to how pieces are joined or paired.
- `demo/plugin.js`'s PORT block (Gears, Wheels, Crank, Pens, Clock, Controls, Presets,
  the constructor's defaults, GetParameterDisplay, SetFloatParameter/applyPreset) is held
  to the C++ by `demo/tools/crosscheck/crosscheck.sh` (verify.sh runs it; needs node,
  ~90 s): change the C++ and the port with it. It builds the printer
  `-ffp-contract=off` and replays the plugin's own powf/logf into the port
  (`libm_record.c`, DYLD_INSERT_LIBRARIES); four mutants must fail.
- Sheet::Render's port (passes, blends, per-run draws, uniforms) is NOT in that check.
  `frames.mjs` compares whole frames with cgtest; rerun it after touching either.
  Since 0.6.4's straight-alpha source, "Clear Paper, Cover" is 99.954% identical
  with 4 pixels more than one level off (worst 16), all where alpha is tiny: the
  old "every pixel within one level" no longer holds for that case.
- The page's canvas is premultiplied, so `plugin.js` sets `StraightAlpha` only on
  frames.mjs's offline target; the visible picture stays premultiplied. The repeat
  guard is NOT ported (the page draws each instant once) and the comments say so.
- `demo/vendor/` is the shared kit: never edit it. Re-vendor from the backend's
  `origin/main` (`git show origin/main:resolume-demo/kit/<f>`), not from a shared checkout.

## Notes
- ☠️ **Resolume draws each instant several times** (preview, output,
  thumbnails) with the same SetTime, and Clock's 1/240 s floor turned each extra
  call into more line: drawn three times a frame the machine ran ~1.5× Speed, a
  Sync figure finished before its bar line, Fade cleared early. A call whose host
  time moved less than `kRepeatSeconds` (0.5 ms) is a repeat, at most
  `kMaxRepeats` (8) in a row; a repeat calls `Sheet::Present` (pass 3 only) and
  advances nothing: not the crank, the clock, or `drawnHostTime`. Past 8 the clock
  is stopped and the call counts, so a paused drawing still creeps. A resize is
  never a repeat. Controls are still read fresh on a repeat.
- ☠️ **A SOURCE's output is read as STRAIGHT alpha, an EFFECT's as
  premultiplied** (Arena 7.29). The sheet is worked out premultiplied in both
  builds and the source divides it out last (`StraightAlpha`, set when there is
  no clip). Written premultiplied, Clear Paper's soft edges and Opacity < 1 were
  darkened twice. On the effect, Paper from Clip takes the clip's alpha as the
  paper's: an opaque sheet of a keyed clip was black where clear, white printed
  as a negative, with dark halos. `--alpha` is the test.
- ☠️ **Hand the host's GL state back exactly.** `SavedGLState` covers the clear
  colour, active unit, textures on units 0-2, program, VAO, array buffer and both
  framebuffers as well as viewport and blend; `Sheet::InitGL` is wrapped too. The
  SDK's Scoped* helpers unbind to 0 rather than restore. `--glstate` checks it
  against a host state that is not all zeros.
- ☠️ **No shell and no file work in a constructor.** Arena 7.29 builds an
  instance while another thread deinitialises the plugin, and a slow constructor
  is overtaken (Spasis crashed that way). `diag::init()` only sets a flag; the
  folder (made with mkdir(2)), the file name and "plugin loaded build=" wait for
  the first real line. `--construct` limits the first constructor in a fresh
  process. The one exception is `installBundled`, which must be in the
  constructor and costs one small ledger read once it is up to date.
- **The figure is what the gears do; nothing evaluates a curve.** Two integers
  in, a geometry out. If you are tempted to draw a spirograph, the machine is
  wrong somewhere.
- **A closed figure retraces its own line for ever, and that is a theorem, not
  a bug.** Creep, Skip or Layers is what keeps a drawing alive; one of them is
  on in the defaults and `--liveness` is the test.
- **Slip carries across a closure ONLY when the pen never lifts** — a stack of
  one is somebody who has not stopped turning.
- **The sheet holds optical density, never a colour.** `paper * exp(-density)`.
  That is what makes crossings correct, and what lets the palette change
  mid-drawing.
- **`--liveness` measures inked AREA, not frame difference.** A dead machine
  still darkens the line it is retracing; what it stops doing is reaching
  anywhere new.
- **`--beer` must run off saturation.** At a high flow the identity it checks is
  `0 = 0 × 0` and it passes against any renderer at all.
- **Flow is multiplied by the nib width and by the scale**, so it means darkness
  rather than ink-per-quantum. Skip it and Nib becomes a darkness control.
- **A parameter change must NOT clear the sheet** — the opposite of the fleet's
  GPU habit. The sheet is the drawing.
- **The paper's tooth is applied at deposit, not at readout.** Grain and Tooth
  are two controls because they are two questions.
- **The paper's alpha is COVERAGE, and it is zero under the transparent pen.**
  `Blend → Cover` and `Lift` write it; the ink pass is `GL_ONE,
  GL_ONE_MINUS_SRC_ALPHA` in every mode, which at alpha 0 is the add it always
  was. Fold-ins go OVER, the way back goes UNDER. `--blend` is the test.
- **`On Closing → Keep Going` is not `Layers = 1`.** A stack of one keeps the
  pen down but still counts the closure, and Fade by Figure settles on it;
  Keep Going never sets `Run::closes` at all.
- **`Unless Faded` is Keep Going decided per figure, by time.** The machine is
  handed `CrankParams::closeWithinSeconds` -- the Fade time, or zero -- and a
  figure that has been on the paper longer than it when it comes home is the
  same non-event. `machine/` never learns what a fade is. `--unlessfaded`.
- **Presets are an OVERRIDE, not a write** — Resolume does not reliably consume
  value events (Arena 7.29 does, but only on a layer that is rendering).
  `seedHostValues()` must run before `applyPreset` can.
- **The OFX build replays from frame zero**, because paper does not forget.
  Linear renders are cheap; backward scrubs are not.
- **CI runs the invariants CONCURRENTLY**, as background jobs, not through
  `--all`. Each check is its own process with its own GL context. Serially they
  were five minutes on a runner with no GPU and 1.5 seconds on this Mac --
  software rasterisation is the entire cost. `tools/verify.sh` compares its own
  check list against ci.yml's, because a check added to one and not the other
  just stops running.
- ☠️ **Never render or preview a sequence below 24 fps.** `Clock` clamps a frame
  to [1/240, 1/24] s, so a 10 fps preview advances the drawing at 41% speed and
  comes back with half its figures unfinished — with the plugin entirely
  correct.
- **An EVENT cue fires once.** Every other cue is re-applied every frame from
  its time; an event re-applied every frame re-fires its rising edge, and
  `New Sheet` held at 1 wipes the paper sixty times a second.
- **At a section boundary in the cue sheet: parameters first, wipe second**, and
  `Print` after the wipe — it re-renders what is already on the sheet.
- **`Centre` is ±1.5, not ±2** — at ±2 both ends of Centre Y are off the sheet
  and the control reads dead.
- `PlainDisplay` exists because `CFFGLPlugin::GetParameterDisplay` segfaults on
  a harness-constructed instance.
- `sample`, `input`, `output`, `filter`, `common`, `active`, `half` are GLSL
  reserved words. Shader errors surface only at runtime, in the diagnostics log.
- FFGL truncates every parameter name at 16 characters. `cgtest --names`.
- `SetParamInfo` clamps a STANDARD default into 0..1 before `SetParamRange` can
  widen it; `FF_TYPE_INTEGER` is exempt, which is why tooth counts work.
- Override `SetTextParameter` to return FF_SUCCESS for the About block, or no
  host can instantiate the plugin at all.
- `cogwheel_core` is an OBJECT library, not STATIC — the plugin registers itself
  from a file-scope constructor nothing references by name.
- macOS build must be universal. Verify with `lipo`, never the build log.
- FFGL IDs are `CW01` / `CW02`. `CG01` was already cartridge's.
- Public repo. "Commit" = commit **and** push.

## Not done yet

- **First contact is DONE for FFGL** (Arena 7.27.1, macOS and Windows) **and for
  OpenFX** (Resolve Studio 21.0.2.4 lists both plugins; ofxprobe renders one) —
  2026-08-27, see `docs/NOTES.md`. Since v0.6.2 both plugins render as tools on
  Resolve 21.1's Fusion page (2026-10-04; Cogwheel Ink over a MediaIn). Still
  outstanding: its CPU renderer has not been compared against the GPU one frame
  for frame.
- ⚠️ **`~/Library/OFX/Plugins` is silently ignored by Resolve.** The bundle must
  be in `/Library/OFX/Plugins` (needs admin) or reached by `OFX_PLUGIN_PATH`. An
  OFX plugin in the user path looks exactly like a broken one.
- **The browser demo exists since 2026-10-28** (see Browser demo above), so step 1c
  of the release checklist applies: a release that changes a shader, a control or
  the machine changes the page too. The OpenFX build is not on it. (The line that
  stood here said "no browser demo", and before that "no release"; both were true
  when written and read as true long after.)
- **v0.6.4's repeat, alpha and GL-state fixes are proved in cgtest, not by
  measuring Arena.** It has been loaded in Arena 7.29 on macOS (presets checked
  with `arena_presets.py check`) and in Arena 7.27.1 on Windows (both plugins
  pass the fleet's gate; all 22 presets recall exactly), but nobody has watched
  it in Arena's window.
- **Two constructor-adjacent paths are unmeasured or unfixed.** `Config.cpp`
  still makes Export XML's folder with `system( "mkdir -p" )` (on the button,
  not in a constructor). Every constructor calls `config::PickerStart()` for
  Load XML's default, which on Windows asks `SHGetKnownFolderPath`;
  `--construct` runs on a Mac and has never timed that.
- **The OpenFX CPU mirror did not get 0.6.4's alpha changes.** Its Paper from
  Clip still takes the clip as an opaque sheet (`sheet[ c ] = clip[ c ]`, alpha
  1). StraightAlpha is a shader uniform for Resolume's source and has no OFX
  counterpart; the CPU renderer's output is as before.
- **The classic set's tooth counts in `machine/Wheels.cpp` are unverified.**
  They are what the published part lists give and have not been checked against
  a set in hand; `Ring` and `Wheel` are free integers precisely so that nothing
  depends on them being right. The twelve hole positions are openly a model.

## Diagnostics

`source/Diag.{h,cpp}` — log file only, no crash handler (this runs inside
Resolume), no bundle command. It covers the failures that all look identical
from outside ("it does nothing"): a shader that will not compile, a sheet that
would not allocate, and a preset dropping back to Custom. `init()` only turns
logging on; the folder, the file and the build line come with the first line
written (see Notes). The Arena preset installer logs one line through
`diag::info` when it does anything.

    ~/Library/Logs/cogwheel/cogwheel.YYYY-MM-DD.log
