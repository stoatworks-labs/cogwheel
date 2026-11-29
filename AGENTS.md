# cogwheel — orientation for another LLM (or a newcomer)

A Spirograph, as two FFGL plugins for Resolume and one OpenFX plugin for
Resolve.

`CLAUDE.md` is the command reference. This file is the *why*.

---

## The one idea

**The figure is what the gears do. Nothing evaluates a curve.**

Cogwheel models a real machine: a toothed ring pinned to paper, a smaller
toothed wheel rolling around inside it in mesh, and a pen dropped through one of
the wheel's holes. `machine/Gears.cpp` turns two tooth counts into a geometry;
`machine/Crank.cpp` turns a hand into an angle; the pen goes where it is
carried, and ink comes off it. There is no hypotrochoid-drawing code and there
must never be one.

That rule is the same one `vectrix` has in a different domain, and it earns its
keep the same way: **if you are tempted to draw the thing, the machine is wrong
somewhere.**

### What falls out of it

- **The ratio is two integers, because gears mesh.** A wheel cannot roll by
  anything but a whole tooth, so 96/32 closes in one turn with three lobes and
  96/31 takes thirty-one turns and has ninety-six. That is not an approximation
  of a float ratio — it is *why* those figures are what they are, and it is why
  `GetParameterDisplay` can tell the operator the answer before they let go of
  the slider.
- **The pen holes are discrete too.** `Snap to Holes` is not a convenience: a
  real wheel has a row of holes and the drawing you get is one of twelve, not
  one of a continuum.
- **Slip is the only honest way to keep a drawing alive.** See the trap below.
- **Ink is subtractive, which makes crossings correct for free.** Beer's law,
  not alpha blending. See `render/Shaders.h`.
- **The multicoloured drawing is a stack of figures**, laid one on top of the
  next as each closes, because that is how a person makes one.

---

## The shape of it

```
per rendered frame:
  0 a repeat?            host time moved < 0.5 ms since the last frame that
                         advanced (at most 8 in a row, same sheet size):
                         Sheet::Present() -- pass 3 only -- and stop
  1 Clock::Update()      host ms/s calibration, then delta seconds
  2 Resolve()            0..1 params -> engineering units, both hosts
  3 Crank::Advance()     -> a block of Steps and the Runs they fall into
       - solve the geometry from the CURRENT layer's train
       - advance theta, accumulate creep, roll for a skipped tooth
       - on closure: lift the pen, next hole/wheel/colour, maybe wipe
  4 Sheet::Render()
       - fade    multiply the density in place (GL_ZERO, GL_SRC_COLOR)
       - ink     one instanced quad per step interval, additive
       - sheet   paper, grain, exp(-density), negative, gears, composite
```

### Directories

- `source/machine/` — the machine. **No GL, no host, no FFGL.** That is what
  lets the OpenFX build link it unchanged and the harness check the arithmetic
  without a context.
  - `Gears.{h,cpp}` — two integers to a geometry, and a pen position. Pure
    maths.
  - `Wheels.{h,cpp}` — the tooth counts of a real set, and the modelled holes.
  - `Crank.{h,cpp}` — the hand, the slip and the stack of layers.
  - `Pens.{h,cpp}` — pen colours, and the conversion from a colour to an
    absorption. The file that means "ink is subtractive".
  - `Clock.{h,cpp}` — the host clock's unit, measured rather than guessed.
- `source/render/` — the only place the picture exists.
- `source/ofx/` — the CPU mirror of the renderer, and nothing else.

---

## Traps

Ordered by how much time they cost.

### ☠️ Resolume draws each instant more than once, and the clock's floor made every one count

Resolume draws an instant two or three times (its preview, its output, its
thumbnails; more with monitors open), and hands every call the same `SetTime`.
The crank, the ink and the fade are all per elapsed time, so in principle a
repeat costs nothing. In practice `Clock` clamps a frame to [1/240, 1/24] s, and
the floor turned a call that took no time into 1/240 s of drawing: drawn three
times a frame at 60 fps the machine ran half as fast again as Speed said, a Sync
figure finished before its bar line and Fade cleared early. Every offline test
passed, because the harness drew each frame once.

Since 0.6.4 `ProcessOpenGL` compares the host time with `drawnHostTime`, the
time of the last call that advanced anything. Moved by less than
`kRepeatSeconds` (0.0005 s, the fleet's figure) at the size the sheet was last
drawn at, the call is a repeat: `Sheet::Present()` runs pass 3 (the composite
into the host's framebuffer, shared with `Render` as `composite()`) and nothing
else moves, not the crank, not the clock, not `drawnHostTime`. More than
`kMaxRepeats` (8) in a row is a stopped clock, a paused clip, and that call
counts again, so a paused drawing creeps on one call in nine as it always crept.
The controls are read fresh on a repeat, so a paper colour changed between two
draws of one instant shows on the second; a New Sheet pressed between waits for
the next real frame.

`cgtest --repeat N` draws every frame N times with the full host sequence,
`SetTime` included, and `verify.sh` requires seven cases (the crank, a skip, a
fade, a Sync rate, the Fade by Figure fold-in, the overlay, the effect) to be the
same bytes once and three times a frame. ⚠️ A check that pins a frame count would
hide a regression here, which is why `--repeat` is a separate mode.

### ☠️ Straight alpha out of a source, premultiplied through an effect

Measured in Arena 7.29 (on downpour): Resolume reads an FFGL **source's** output
as **straight** alpha, and an **effect's** input and output as
**premultiplied**. A source writing alpha 0.5 premultiplied comes out at a
quarter. The sheet shader works premultiplied in both builds, which is what the
effect hands back; the source build (the one with no clip) sets `StraightAlpha`
and divides the alpha out as its very last step, leaving an opaque pixel exactly
as it was. Before 0.6.4 the soft edge of every line on Clear Paper, and anything
below 100% Opacity, was darkened twice.

The effect has the other half: the clip it is handed is premultiplied, so with
Paper from Clip the sheet is already the clip's colour times its alpha, and the
paper is only as present as the clip is (`alpha = mix( 1, clipAlpha,
PaperFromClip )`). Taking the clip as an opaque sheet turned a clear surround
opaque black, a soft edge into a dark halo, and, printed as a negative, clear
pixels white. `cgtest --alpha` composites each build's output the way the host
will, against renders whose right answer needs no alpha: Clear Paper over white
is the drawing on white paper, Opacity ½ over black is half the opaque frame, and
Paper from Clip leaves nothing where the clip is clear.

The OpenFX CPU mirror was not changed: its Paper from Clip still treats the clip
as opaque.

### ☠️ The host's GL state is the host's

The SDK's `ffglex::Scoped*` helpers unbind to 0 on the way out rather than
restoring, and `PaperBuffer::ClearTo` sets the clear colour. A host that clears
or draws with what it last set then gets ours. `SavedGLState` (in
`render/GLState.h`) now covers the clear colour, the active unit, the textures on
units 0 to 2 (the sheet pass uses three), the program, the VAO, the array buffer
and both framebuffers, as well as the viewport and blend it always had, and
`Sheet::InitGL` is wrapped in it too: making the blank texel, the VAO and the
programs binds all three. `cgtest --glstate` sets a host state that is not all
zeros and checks InitGL and every frame hand it back.

### ☠️ No shell and no file work in a constructor

Arena 7.29 builds a new instance while another thread deinitialises the plugin,
and the SDK reads its prototype straight after the constructor returns, unlocked;
a slow constructor is overtaken and Arena crashes (Spasis found it). Cogwheel's
first constructor took 3.4 to 7.8 ms, because `diag::init()` made the log folder
with `system( "mkdir -p '…'" )`, a shell that a quote in `$HOME` would also have
broken. Now `init()` only sets a flag; the folder (made with `mkdir(2)`, level by
level), the file's name (the first `localtime` loads the time zone) and the
`plugin loaded build=` line wait for the first line there is to write.
`cgtest --construct` times the first construction in a fresh process
(`--construct-first`, three tries, best kept) and fifty more.

Still outside that: `Config.cpp` makes Export XML's folder with `system( "mkdir
-p" )` (on the button, not in a constructor), and every constructor calls
`config::PickerStart()` for Load XML's default, which on Windows is
`SHGetKnownFolderPath`. `--construct` has never timed that on Windows. The Arena
preset installer is the deliberate exception: see below.

### A drawing that has closed is finished, and no amount of tuning fixes it

This is the one that will be reported as a bug, and it is arithmetic.

The figure closes after `n / gcd(N,n)` turns of the ring. From that instant the
pen is on its own line again, and every subsequent turn deposits ink where ink
already is. The picture stops changing. That is what a Spirograph *is* — a
drawing is finished when it is finished — and it is the exact analogue of
escapement's Banach problem in a different mechanism.

There are exactly three ways out, and all three are things a person at the table
actually does:

- **Creep.** The mesh is not quite true. A fraction of a tooth per turn
  precesses the figure so it never quite lands on itself, and the drawing keeps
  growing. It is on by default in the constructor and in preset 1.
- **Skip.** A jumped tooth. Discrete, startling, and the classic way a real
  drawing is ruined.
- **Layers.** Lift the pen when a figure closes and start another.

`cgtest --liveness` is the test that fails if anybody turns all three off in the
defaults. It measures **inked area**, not how much the frame changed, and the
difference is the whole test: a dead machine is not a still one — the pen is
still going round and still darkening the line it is retracing — so "how much did
the picture change" reports a stopped drawing as very much alive. That was the
first version of the test and it was useless. What a dead machine stops doing is
reaching anywhere *new*.

**`Keep Going` (#21) is the fourth way out, and it is not `Layers = 1`.** A
stack of one keeps the pen down but still *counts* the closure -- `Run::closes`
is set, `FiguresClosed()` ticks, and with Fade by Figure on the drawing so far
settles and fades at every closure. Under `On Closing → Keep Going` a closure
is not an event: nothing is counted, folded, wiped or moved; theta is wound
back by one figure so it stays bounded, which is exact because a closed figure
is periodic in theta for any fixed slip. `cgtest --keepgoing` checks the pen
does not move at the wind-back and that Fade by Figure has nothing to take.

**`Unless Faded` (#25) is the same non-event, decided per figure by the
fade.** The reporter asked what would happen if a pattern did not close when
its start had faded, and whether that was Keep Going: it is, for that figure.
The crank is handed a time and nothing else -- `closeWithinSeconds`, which
`Controls.cpp` sets to the Fade time -- and a figure that has been on the
paper longer than it when it comes home carries on exactly as Keep Going
would; a quicker one closes as `On Closing` says. The threshold is the fade
time itself because the sheet multiplies density by `exp( -dt / fade )`, so
"older than the fade" is "ghosted to under a third", and because it is the one
number the operator already set: turn Fade up past a figure's lap and it
closes the next time round. The rule holds under Fade by Figure too, where the
figure in progress does not literally fade, so the switch means one thing
whichever fade is on. `machine/` never learns what a fade is, which is what
keeps the OFX build and the harness honest. `cgtest --unlessfaded`.

⚠️ **Slip carries across a closure only when the pen never lifts.** A stack of
one figure is somebody who has not stopped turning: the wheel stays in the ring,
`theta` carries on, and the accumulated creep goes with it. A stack of more than
one is a pen being taken out and put back, so the slip is gone. Resetting it in
both cases makes a one-layer drawing retrace its own line for ever; carrying it
in both cases makes every layer of a stack progressively more rotated than the
one before for no reason anybody would recognise.

### The sheet holds density, not a picture

Read `render/Shaders.h` before touching either the ink pass or the sheet pass.

`paper * exp( -density )` is the whole display model and it is not decoration.
It is what makes red over blue come out the near-black it does on paper. It is
what lets the paper colour and the palette change without invalidating what is
already drawn — the buffer never contained a colour to be wrong about. And it is
what makes the plugin's most decisive test possible: at a crossing,

    shown(crossing) × paper = shown(only A) × shown(only B)

with no reference to flow, nib, speed or colour. `cgtest --beer` asserts exactly
that, and additive blending misses it by a mile.

**The alpha channel is coverage, and only the opaque pens write it.** `Blend`
(#20) added a paint marker and an eraser to the box. Both are the same
operation: hide a fraction `1 - exp( -Hiding * deposit )` of what is under the
nib, and put the pen's own absorption there (or nothing, for the eraser). The
buffer's alpha carries that fraction, the ink pass draws with `GL_ONE,
GL_ONE_MINUS_SRC_ALPHA` in every mode -- at alpha 0, which is what the
transparent pen writes, that is the add it always was -- and the Fade by
Figure split composites the figure in progress OVER the settled sheet at the
fold-in and the settled sheet UNDER it on the way back. The hiding fraction has
Beer's shape on purpose: two half-coats compose to exactly one whole one
however the path is chopped, so `--detail`'s argument holds for hiding too.
`cgtest --blend` is the identity, and it is as parameter-free as `--beer`:
`shown( A then B ) = shown( only A )^( 1 - h ) * shown( only B )`, with `h`
read off the only-B render.

⚠️ **A test that measures a saturated crossing passes trivially.** The first
version of `--beer` ran at a flow where every channel transmitted under 1e-6, so
the identity it checked was `0 = 0 × 0`. It would have passed against a renderer
that added. The flow is now chosen to put every channel in the middle of its
range, and the comment in the test says why.

### Ink per unit distance, or per unit time — and Flow is neither

`Pen Type` is a real distinction between two real classes of pen, not a look.
A ballpoint's ball rolls, so its quantum is `length` and the spreading in the
fragment stage cancels it exactly: the same darkness at any speed. A fibre tip
feeds by capillary action, so its quantum is `dt`, nothing cancels, and the
dwell law falls out.

**`Flow` is multiplied by the nib width in `Controls.cpp`, on purpose.** The
renderer's `flow` is ink per quantum, and a line's peak density goes as
`flow / sigma` — so without that multiply, Nib would be a darkness control with
a width side effect and every preset would need retuning the moment anybody
touched it. It is also the physical answer: a broader nib delivers
proportionally more ink, which is what makes it broader rather than blurrier.

The `scale` factor beside it does the same job for the framing, and cancels
exactly for a ballpoint. It deliberately does **not** cancel for a fibre tip: a
bigger figure at the same crank means a faster nib and a thinner line, which is
correct.

⚠️ **The Flow range was wrong by two orders of magnitude in the first draft**,
because it was copied from a renderer whose deposit was per second and whose
nib was fixed. Every preset rendered as a black scribble. If a whole set of
presets is saturated, suspect the mapping, not the presets.

### A parameter change must not clear the sheet

The opposite of the fleet's usual GPU habit. **The sheet is the drawing.**
Wiping it because somebody nudged the pen colour throws away the thing the
plugin exists to make. Only three things may clear it: `New Sheet`, the crank's
own end-of-stack wipe, and a change of output resolution (which reallocates the
buffer and has no sensible alternative).

### Presets, and the host that ignores your events

Resolume does **not** reliably consume `FF_EVENT_FLAG_VALUE`: Arena 7.29 does,
but only on a layer that is rendering. Otherwise it carries on pushing the
values it still believes in, and those arrive as ordinary `SetFloatParameter`
calls carrying a changed value — so the naive "an edit to a covered parameter
drops to Custom" rule fires on the host's own echo, immediately, every time.
Seven plugins in this fleet shipped with that bug.

The fix, carried here from vertigo: keep `hostValues[]` — what the host last
*sent* — separately from what the plugin renders with, and judge by what the
value **is**, never by that it changed. The tolerance is a quantisation
allowance (1e-3), deliberately looser than the 1e-4 used for "did a covered
parameter move?", and a value matching the preset must be **ignored, not
written**.

⚠️ `seedHostValues()` must run **before** `applyPreset` can. Seeding lazily from
`params[]` inside the guard records the preset's own values as the host's
opening position, and the bug comes straight back.

`cgtest --hosts` drives three host behaviours (honours the events / ignores them
/ honours-but-quantises) across every preset, with no GL.

### Resolume's own preset menu: a factory row sets the Preset control and nothing else

From 0.6.4 both plugins carry eleven presets for Resolume's own menu (the
dropdown at the top of the panel), compiled in and written into
`Documents/Resolume <Edition>/Presets/Sources/SW Cogwheel/` and
`…/Video Effects/SW Cogwheel Ink/` by the first instance in Arena or Avenue,
before Resolume reads that folder. The kit is stoatworks-backend's
`resolume-presets`: `arena_presets.py harvest|build|check|shots`, with
`source/ArenaPresets.{h,cpp}` and `cmake/ArenaPresets.cmake` vendored by its
`sync.sh` (never edit the copies). `installBundled` is called in the constructor
on purpose: the SDK builds a prototype instance when the plugin loads, before
Arena lists its presets. It runs once per process, only in Arena or Avenue,
never deletes, never overwrites a file it did not write, keeps an untouched file
of ours current, and leaves an edited or deleted one alone, by a ledger in
Application Support / `%APPDATA%`. Once the ledger is current it costs one small
file read. `STOATWORKS_ARENA_PRESETS=off` stops it.

The workflow: change `source/Presets.h` or `presets/arena-extra.json` →
`tools/arena_presets_table.py` (rewrites `presets/arena.json`) →
`arena_presets.py build .` (rewrites `presets/arena/**.xml`) → rebuild →
restart Arena → `arena_presets.py check .`. `verify.sh` checks the two generated
files are current; the kit half skips without the backend checkout.

⚠️ **A factory row in Arena's menu writes only `Preset`**, and its `leave` lists
the 33 columns the row covers. Writing every value as well was the first
attempt, and it failed in Arena 7.29: on a rendering layer Arena pushes the
controls in its own order and Preset last, so the first control that differed
from the row the instance was on read as the operator taking over, the plugin
dropped to Custom and raised the value event, and Arena, having consumed it,
never sent Preset. Every row but the default came back Custom with the right
picture. Setting only Preset is exactly what picking the row from Cogwheel's own
dropdown does, so the two menus agree by construction.

The three extras (Spectrum Stack, Neon Petals, Gouache on Kraft) are not rows:
they set Preset to Custom and write every control. A preset never touches Sync,
Seed, Unless Faded, Clear Paper, Ink from Clip, Paper from Clip, Centre X/Y, the
Gear Tint, Load XML, or the output level (the source's Opacity; Cogwheel Ink's
Mix and Arena's Opacity). Choices are written by option NAME, looked up in the
harvested `presets/arena-schema.json`, never by position.

Arena keeps a control by its NAME, and FFGL cuts names at 16 characters. Rename a
control and every saved composition and preset loses its value.

Checked in Arena 7.29 on macOS through its REST API (`arena_presets.py check`):
all eleven listed for each plugin, each applying exactly what `arena.json` asks
for; the contact sheet looked right. On Windows: in Resolume Arena 7.27.1 on software rendering, both plugins pass the fleet's Arena gate and all 22 presets are listed and recall exactly.

### The OpenFX build replays from the beginning, and cannot do otherwise

Most of this fleet's OFX ports bound their replay at a warm-up window, because a
phosphor forgets and a delay line runs out. **Paper does not.** The sheet at
frame 900 is every stroke since the drawing started, so a warm-up window would
produce a *different drawing* — one missing everything laid down before the
window opened.

So `CogwheelOFX.cpp` replays from frame zero. A linear render costs nothing per
frame beyond that frame's own strokes; scrubbing backwards through a long
drawing is slow and gets slower the further in you are. That is stated in the
plugin description rather than hidden.

### ☠️ The OFX declaration table is in panel order: never index it by id

The panel shows Pen Type and Blend before Ink, while `ParamId` numbers Ink's three
components first, so for ids 19 to 23 `kDecls[ id ]` is not the declaration of `id`.
`applyPreset` looked declarations up that way. For Ink it took Pen Type's kind,
Option, and wrote one int through the Ink RGB handle, which the host read as a
colour of 4.9e-324; for Ink's green it took Blend's kind against a null handle and
segfaulted. So picking any factory preset in the OpenFX build crashed the host.
v0.6.1 shipped that table; v0.6.2 is the fix.

`declFor()` now finds a declaration by its id. `kDecls` is `constexpr`, and a
`static_assert` proves every id before the About block has exactly one declaration
-- the count check that was already there passes a table in any order.

Checked under `ofxprobe`: all eight presets apply in both plugins (each died with
SIGSEGV before), Ink receives the preset's colour, and a render with no preset
picked is byte-identical to before.

### ☠️ Resolve's Fusion page reports no frame rate on its clips, and a missing property throws

Found 2026-10-03 in a real DaVinci Resolve Studio 21.1, on the fleet's sibling ports
(Fusion page: MediaIn → OFX tool → MediaOut, then a render job): the job failed with
"The Fusion composition … could not be processed successfully". Fusion gives
`kOfxImageEffectPropFrameRate` on the effect but on no clip, and leaves out the
clips' unmapped rate and range. The Support library turns a missing property into a
C++ exception (`PropertyUnknownToHost`), and one thrown out of `render` is
`kOfxStatErrMissingHostFeature`: a failed frame. This port read the clip's rate
unguarded, so it failed every frame there.

`framesPerSecond()` in `source/ofx/CogwheelOFX.cpp` asks the output clip, the source
clip and the effect, each in its own `try`, and takes the first positive, finite
rate; otherwise 24, Resolve's default timeline rate. In Fusion that is the effect's
rate, which follows the timeline: a raw-API probe plugin read 24 there in a 24 fps
project and 25 in a 25 fps one (2026-10-04). So in Fusion the drawing machine runs
at the composition's own rate, as the plugin description and the README say. A host
that reports zero now gets 24 as well, where this file used to assume 25. **Read no
host property in an action without a guard**, and never let a clip's frame range
bound a fetch. This port reads no frame range.

Checked against a test host stricter than Fusion, which withholds the effect's rate
too (`ofxprobe --quirks fusion`, a scratch build of resolume-ofx-bridge's probe):
the previous build fails under it with `kOfxStatErrMissingHostFeature`; this one
renders at the 24 fps fallback, byte-identical to a 24 fps host's render and unlike
a 25 or 30 fps one, in the plugin's own context and in General; and a host that
reports a rate gets exactly the output it got before.

### Declare the output frame-varying, or Fusion repeats a generator's first frame

`getClipPreferences` calls `setOutputFrameVarying( true )`. The machine keeps
drawing as time passes: every frame adds strokes. Without that declaration a host
may treat the output as fixed while the inputs and parameters hold still. Measured
2026-10-04 in Resolve Studio 21.1's Fusion page: every fleet generator rendered
frames 20-22 byte-identical, none having declared it, and with the declaration they
animate.

Cogwheel's generator was one of them: frozen before, moving after. Its effect, fed
by a MediaIn, was re-rendered every frame either way.

The flag changes no pixels: `ofxprobe` renders byte-identical with and without it,
on a moving sequence, on a still and under `--quirks fusion`.

### Everything else

- **`Centre` is ±1.5 paper units, not ±2.** At ±2 both ends of Centre Y put the
  whole figure off the sheet, so the control was identical at each end and
  `tools/sweep.py` correctly called it dead. It was the first thing that tool
  found.
- **The paper's tooth is applied at DEPOSIT, not at readout.** That is the
  difference between paper that takes ink unevenly — where a second stroke over
  the same fibre also takes less — and a grey texture over a finished drawing.
  `Grain` (visible tooth) and `Tooth` (uneven take-up) are two controls because
  they are two questions.
- **`CFFGLPlugin::GetParameterDisplay` reads a back-pointer the SDK sets from
  its C entry point**, which is null in an instance the harness constructed
  directly. Falling through to it is a segfault, not a blank column. Hence
  `PlainDisplay`.
- **`cgtest --list` prints an option's ELEMENT range**, not the 0..1 the SDK
  reports, because `tools/sweep.py` parses it and would otherwise sweep every
  dropdown between its first two entries.
- `sample`, `input`, `output`, `filter`, `common`, `active`, `half` are GLSL
  reserved words. Shader errors surface only at runtime, in the diagnostics log.
- FFGL truncates every parameter name at 16 characters. `cgtest --names`.
- `SetParamInfo` clamps a STANDARD default into 0..1 before `SetParamRange` can
  widen it. `FF_TYPE_INTEGER` is exempt, which is the whole reason the tooth
  counts can be tooth counts.
- Override `SetTextParameter` to return `FF_SUCCESS` for the About block, or no
  host can instantiate the plugin at all.
- **Windows Documents is a known folder, never `%USERPROFILE%\Documents`.**
  OneDrive moves it, and no environment variable follows. `Config.cpp` asks
  `SHGetKnownFolderPath` and keeps every path UTF-8, converting to UTF-16 only at
  the file system. Load XML's default is a FOLDER on purpose: the SDK feeds the
  default back through `SetTextParameter` at instantiation.
- `cogwheel_core` is an OBJECT library, not STATIC — the plugin registers itself
  from a file-scope constructor nothing references by name.
- macOS builds must be universal. Verify with `lipo`, never the build log.
- The four-character FFGL IDs are `CW01` and `CW02`. `CG01` was already
  cartridge's.

---

## The browser demo (2026-10-28)

`demo/` is <https://cogwheel-demo.stoatworks-labs.com>, built to the fleet's
`resolume-demo` kit rules (`~/Projects/resolume/specs/DEMO-BRIEF.md`), from slipstream's
demo. Both FFGL plugins on one page; the OpenFX build is not on it. What a reader of it
must know:

- **The shaders are the plugin's**, all eight pieces of `render/Shaders.cpp`, spliced by
  `demo/tools/check_shaders.py --write` into `demo/shaders.js` and compared character for
  character. It also fails on a piece it does not list and on a change to the JOIN or the
  PAIRING on either side: `vertexSource()` is kConstants + body, `fragmentSource()` adds
  kFragmentHelpers, and `Sheet::InitGL` pairs them into four programs. **All four compile
  and link in WebGL2 as spliced** (ANGLE on Metal, M4 Max; SwiftShader too). The sheet is
  RGBA32F and every pass into it blends, so the page needs `EXT_float_blend` as well as
  `EXT_color_buffer_float`, and stops with its own message without either. It does NOT
  fall back to half-float: Sheet.h says why, and it is the same reason.
- **The machine is a port, held to the C++ to the bit.** `demo/plugin.js`'s PORT block
  (Gears, Wheels, Crank, Pens, the host-clock branch of Clock, Controls' Resolve and option
  names, Presets.h, the constructor's defaults, GetParameterDisplay, SetFloatParameter and
  applyPreset) runs under node in `demo/tools/crosscheck/`. `printer.cpp` runs
  `scenario.txt` on the plugin's own sources, the real `CogwheelPlugin` included for the
  display strings: 1,204,856 lines (every preset for up to 900 frames, Keep Going held and
  let go, Unless Faded, Sync at two tempos, wheels on and off the set, a sixteen-layer
  spectrum with skips, a 149/150 train outside the ring at Fine and full speed, a train
  that cannot be threaded, New Sheet, and every control swept through its range for its
  mapping and display in eight contexts). **Identical**, all 1,168,470 pen steps
  included.
- **Two things had to be taken out for that to be exact, and both are measured.** The
  printer is built `-ffp-contract=off` (arm64 clang fuses `a * b + c` otherwise; the source
  rounds twice). And V8's Math is not Apple's libm: `Exponential()`'s `powf` differs in the
  last place or two in a handful of cases, so `libm_record.c` (interposed with
  DYLD_INSERT_LIBRARIES) logs the plugin's own powf and logf results and run.mjs replays
  them. Without the replay -- what the page actually computes -- 2 lines differ, a fade
  time and a Size, each a float 1 or 2 ulp apart. cos and sin never differed.
- **Four mutants must fail**, or the match proves nothing: creep a millionth too strong,
  Linear() without its float rounding, one bit of splitmix32's multiplier, Creep's display
  to three places. All four are caught.
- **Sheet::Render's port is not in that check.** The passes, the blends, the per-run
  draws with their attribute offsets, the Fade by Figure split and the uniforms are a hand
  translation. `demo/tools/crosscheck/frames.mjs` checks them as a whole: `cgtest --out`
  and the page's `renderer.offline()` hook (a fresh instance driven as cgtest drives the
  plugin, SetTime( frame / 60 ), read back as toBytes reads it) at 640x360. On
  2026-10-28, in twelve cases (all eight presets, Fade by Figure, Clear Paper + Cover,
  Ink with Ink from Clip and with Paper from Clip, on cgtest's own test clip) every pixel
  was within one level of 255, 99.8% to 99.97% identical; a negative control with Speed
  0.737 against 0.740 fails it (834 pixels over one level, max 239). It needs Chrome and a
  built cgtest, so verify.sh does not run it: run it by hand after touching Sheet.cpp,
  Cogwheel.cpp's frame logic or the GL half of plugin.js. **Since 0.6.4 "every pixel
  within one level" is not exactly true:** with the source's straight alpha, "Clear Paper,
  Cover" is 99.954% identical and 4 pixels are more than one level off (worst 16), all
  where alpha is tiny. The page's canvas is premultiplied, so `plugin.js` sets the
  shader's `StraightAlpha` only on frames.mjs's offline target and shows the
  premultiplied result, which is what Resolume shows once it has composited the
  straight one.
- **What the page does differently, on purpose, and says so:** the integer controls are
  dropdowns (Seed 1 to 99 of 9,999); the colour triples are three sliders, as Arena shows
  them; New Sheet is a toggle the page lets go of after a frame; Export XML, Load XML and
  the About block are not on the panel; `hostIsRestatingItself` is not ported (no host
  echoes values here); Sync runs at 120 BPM (the SDK's default; a browser has no tempo).
  The clock's unit vote is not ported but its [1/240, 1/24] s clamp is, so a redraw while
  paused adds 1/240 s of line and the kit's Restart (a clock jump backwards) does not
  restart the drawing -- New Sheet does. The 0.6.4 repeat guard is not ported either: the
  page draws each instant once, so it has no repeats to guard against (in the plugin a
  paused clip creeps on one call in nine). Switching plugin is a new instance and a clean
  sheet, keeping the controls' values.
- **Verify by looking**: serve `demo/` and load it headlessly (stoatworks-backend's
  `release/cdpshot.py`, or frames.mjs's own pipe driver); `window.cogwheelDemo` exposes the page's pieces read-only, and the line under the
  picture prints the plugin's own Ring and Wheel displays from the port.
