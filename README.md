# Cogwheel

> **AI-assisted project.** This codebase was created with [Claude](https://claude.com/claude-code)
> (Anthropic), directed and reviewed by a human author. The big claim, that the picture is a
> machine rather than a curve, is measured by tests that probe the same code that ships
> (they're listed under Building and testing), and a control sweep that fails if any parameter
> does nothing found one on its first run. Both plugins have been **loaded into Resolume Arena
> 7.27.1 on macOS and on Windows**: they register with the right names, ids and categories,
> expose all of v0.1.0's 48 controls (v0.6.4 has 54) with nothing truncated, render, and hold a
> factory preset through live rendering. v0.6.4 has been loaded in **Arena 7.29 on macOS**,
> where every preset in Resolume's own menu is listed and applies exactly the values it should;
> v0.6.4 on Windows: in Resolume Arena 7.27.1 on software rendering, both plugins pass the fleet's Arena gate and all 22 presets are listed and recall exactly. **DaVinci Resolve Studio 21.0.2.4** lists the OpenFX
> build, which renders correctly through an independent OFX host, and from v0.6.2 both plugins
> render as tools on the Fusion page of **Resolve Studio 21.1**, where earlier builds failed
> every frame. Nobody has compared that output with the GPU's yet, and nothing here has been
> used on a show.

A Spirograph, as two plugins for Resolume Arena and Avenue and as an OpenFX plugin
for DaVinci Resolve.

A toothed ring is fixed to the paper. A smaller toothed wheel rolls around
inside it, in mesh, and a pen dropped through one of the wheel's holes gets
carried along for the ride. That's the whole machine, and everything the plugin
does falls out of it.

**Video:** [What it does, in 68 seconds](https://www.youtube.com/watch?v=_epebasO_is)

**Try it in a browser:** [cogwheel-demo.stoatworks-labs.com](https://cogwheel-demo.stoatworks-labs.com/), both plugins and every control. It's a demo, not the plugin (see [Browser demo](#browser-demo)).

**Seen in the wild:** [VJPandaAU's set, cranking the pen hole live in Resolume](https://www.youtube.com/watch?v=LDlGKthrdzc), shared with permission.

The [project page](https://stoatworks-labs.com/software/cogwheel/) has the downloads, the [user guide](https://stoatworks-labs.com/software/cogwheel/guide/) and the video.

![The toothed ring, the wheel in mesh with it, and two pens' paths in red and blue on paper](docs/hero.png)

<sub>The toothed ring, the wheel in mesh with it, and two pens' paths in red and blue on paper. Rendered by the plugin's own offline harness (`cgtest`) rather than captured from Resolume.</sub>

<!-- downloads:start -->

## Download

**[v0.6.4](https://github.com/stoatworks-labs/cogwheel/releases/tag/v0.6.4)** — prebuilt for macOS, Windows and Linux. Pick your platform:

<details>
<summary><b>macOS</b> — Universal (Apple Silicon + Intel)</summary>

| Build | Download | Size |
| --- | --- | --- |
| Universal (Apple Silicon + Intel) · .dmg disk image | [`cogwheel-0.6.4-macos-universal.dmg`](https://github.com/stoatworks-labs/cogwheel/releases/download/v0.6.4/cogwheel-0.6.4-macos-universal.dmg) | 619 KB |
| Universal (Apple Silicon + Intel) · .zip archive | [`cogwheel-macos-universal.zip`](https://github.com/stoatworks-labs/cogwheel/releases/latest/download/cogwheel-macos-universal.zip) | 545 KB |
| Universal (Apple Silicon + Intel) · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`cogwheel-ofx-macos-universal.zip`](https://github.com/stoatworks-labs/cogwheel/releases/latest/download/cogwheel-ofx-macos-universal.zip) | 506 KB |

</details>

<details>
<summary><b>Windows</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .exe installer | [`cogwheel-0.6.4-windows-x86_64-setup.exe`](https://github.com/stoatworks-labs/cogwheel/releases/download/v0.6.4/cogwheel-0.6.4-windows-x86_64-setup.exe) | 307 KB |
| x64 · .zip archive | [`cogwheel-windows-x86_64.zip`](https://github.com/stoatworks-labs/cogwheel/releases/latest/download/cogwheel-windows-x86_64.zip) | 347 KB |
| x64 · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`cogwheel-ofx-windows-x86_64.zip`](https://github.com/stoatworks-labs/cogwheel/releases/latest/download/cogwheel-ofx-windows-x86_64.zip) | 177 KB |

</details>

<details>
<summary><b>Linux</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .zip archive (OpenFX — Resolve, Vegas, Nuke) | [`cogwheel-ofx-linux-x86_64.zip`](https://github.com/stoatworks-labs/cogwheel/releases/latest/download/cogwheel-ofx-linux-x86_64.zip) | 1.3 MB |

</details>

All builds, checksums and release notes: [github.com/stoatworks-labs/cogwheel/releases](https://github.com/stoatworks-labs/cogwheel/releases).

macOS builds are signed and notarised and open normally. The Windows builds are unsigned, so SmartScreen warns once.

<!-- downloads:end -->

## The one idea

**Nothing here evaluates a hypotrochoid.**

There's a ring with N teeth and a wheel with n teeth, and because gears mesh,
the wheel can only roll by a whole tooth at a time. So every property of the
figure follows from those two integers alone, and you can see *why*:

| Ring | Wheel | Common factor | Lobes | Turns to close |
| ---: | ----: | ------------: | ----: | -------------: |
|   96 |    32 |            32 |     3 |              1 |
|   96 |    52 |             4 |    24 |             13 |
|   96 |    31 |             1 |    96 |             31 |

96 and 32 mesh three to one, so that figure is a deltoid and it's finished
after a single turn. Move one tooth to 31 and nothing divides any more: the same
machine now takes thirty-one turns and lays down ninety-six lobes. A plugin with
a floating-point "ratio" control makes both of those shapes and explains
neither. The Ring Teeth and Wheel Teeth controls tell you the lobe count and the
turn count as you drag them.

Three more things fall out of taking the machine seriously:

**The gears slip, and that's what keeps the drawing alive.** A closed figure
retraces its own line forever, because that's what a Spirograph does, and about
ten seconds in nothing moves again. The way out comes from the toy itself: a real
plastic Spirograph's mesh isn't quite true, and a mesh half a percent out
precesses the figure instead of closing it. `Creep` is that mesh. `Skip` is the
jumped tooth that ruins a drawing, which is the other thing real ones do (usually
just as it was getting good).

**Ink is subtractive.** The sheet builds up optical density and what you see is
the paper through it, `paper * exp(-density)`. So a second pen crossing the
first gives the product of the two transmissions, which is the muddy near-black
it is on the table and which no amount of additive blending can produce. A pen
that lingers lays down more. And because the buffer never held a colour, you can
change the paper, the palette or the pen mid-drawing without anything already on
the sheet going wrong.

**A drawing is a stack of figures.** When one closes you lift the pen, move to
another hole, change the pen and draw the next on top, which is how the
multicoloured Spirograph drawing everybody remembers actually got made. That's
`Layers`. Or you never lift it at all: `On Closing → Keep Going` makes the
closure no event whatsoever, and the figure goes on precessing for as long as
the crank turns. Or you let the fade decide: `Unless Faded` closes a figure
only if it was drawn inside the `Fade` time, so with one fade setting the quick
wheels stack and the slow ones keep going.

If you're ever tempted to draw a spirograph, stop: either it already falls out
of the machine, or the machine is wrong somewhere and that's the bug.

## Two pens, and two of everything else

A real Spirograph came with ballpoint refills, and a ballpoint's ball rolls: it
delivers ink per unit of **distance**, so a line is the same darkness however
fast your hand moved. A fibre tip feeds by capillary action, per unit of
**time**, so it blooms wherever the pen slows down, which at a cusp is a lot.
`Pen Type` is that choice, and both go through the same closed form; the
only difference is whether a step's quantum of ink is `Flow × dt` or
`Flow × length`. Nothing anywhere computes a speed or divides by one.

`Blend` is how new ink meets the ink already on the sheet, and each entry is
something you could actually put in the pen hole: transparent ink, which is what
every pen in the box does and the only one Beer's law describes; opaque pigment
(a paint marker) that hides what's under it and never darkens beyond its own
colour; and a pen that lifts ink off. `cgtest --blend` holds the last two to an
identity as parameter-free as the one for the first.

`Show Gears` puts the ring, the wheel, the arm and the pen on screen, with the
real tooth counts, so you can count them.

## The two builds

| | |
| --- | --- |
| **Cogwheel** | A source. Draws on its own sheet of paper. |
| **Cogwheel Ink** | An effect. The clip can be the paper the pen draws on, the ink the pen picks up, or both. |

What to expect from **Ink from Clip**: excellent on footage with large areas
of strong colour, and mud on anything busy. That's what a pen does to a
picture, and it isn't a setting you've got wrong.

Ink can only ever darken paper, so a pale line on a dark ground isn't something
the machine can make. `Print → Negative` gets you there without cheating: a
drawing, photographed and printed the other way up.

## Presets

Eight of them, and each is a recognisable *drawing* rather than a set of slider
positions, which only works because the gear train is two integers.
`Classic Rosette` is 96/52 with four pens through four holes. `Three Lobes` is
96/32 with the pen near the rim and the creep turned up, so the deltoid walks
round the sheet as it goes. `Slipping Gear` is the ruined drawing, on purpose.
`Show the Gears` is the machine, cranked slowly, with the overlay on.

`Wet Trail` is the one preset that cheats on the machine, and it owns up to it:
a two-second `Fade` turns the accumulating sheet into a moving line. Paper
doesn't fade. Fade is the only control in the plugin that isn't something the
machine can do, and it's there because a VJ needs the sheet to clear.

### In Resolume's own preset menu

From v0.6.4 both plugins also put eleven presets in **Resolume's own preset
menu** (the dropdown at the top of the panel): the eight above, and three that
are Arena-only:

- **Spectrum Stack**: sixteen figures in spectrum pens, each fading away whole.
- **Neon Petals**: a petal figure from outside the ring, printed as a negative,
  so it's pale neon on a dark ground.
- **Gouache on Kraft**: an opaque paint-marker star on brown kraft paper.

There's nothing to install. The first time Arena or Avenue loads the plugin, it
writes them into `Documents/Resolume Arena/Presets/Sources/SW Cogwheel/` and
`Documents/Resolume Arena/Presets/Video Effects/SW Cogwheel Ink/` (Avenue's own
folder in Avenue) before Resolume reads that folder. Loaded anywhere else,
OpenFX hosts included, it writes nothing.

The eight factory ones set **only the Preset control**, exactly as picking the
row from Cogwheel's own Preset dropdown does, so the dropdown names the preset
and the plugin sets the rest. Writing every value as well didn't work: on a
layer that's rendering, Arena sends the controls first and Preset last, so the
first control that differed dropped Cogwheel to Custom and Arena never sent the
Preset at all. The three extras set Preset to Custom and write every control
themselves. None of the eleven touches Sync, Seed, Unless Faded, Clear Paper,
Ink from Clip, Paper from Clip, Centre, the gear tint, Load XML, or the output
level (the source's Opacity; Cogwheel Ink's Mix and Arena's own Opacity).

Cogwheel only replaces a preset it wrote and you haven't changed: edit one and
yours stays, delete one and it stays gone. Delete a plugin's folder to get all
of its presets back, or set the environment variable `STOATWORKS_ARENA_PRESETS=off` to stop it
writing anything.

## Fixed in v0.6.4

- **Drawings ran about half as fast again as Speed said in Resolume.** Resolume
  draws each instant two or three times (its preview, its output, its
  thumbnails) at the same host time, and every one of those draws cranked
  another 1/240 s of line. So a Sync figure finished before its bar line and
  Fade cleared early. A draw at an unchanged time now shows the sheet as it
  stands and advances nothing; more than eight in a row is a stopped clock, and
  a paused drawing creeps on as it always did.
- **Soft edges were darkened twice.** Resolume reads a source's output as
  straight alpha, and Cogwheel wrote premultiplied, so the soft edge of a line
  on Clear Paper, and anything below 100% Opacity, came out too dark. The source
  now writes straight alpha; the effect stays premultiplied, which is what
  Resolume expects of an effect.
- **Cogwheel Ink's Paper from Clip ignored the clip's alpha.** A keyed or
  transparent clip became an opaque sheet: black (white, printed as a negative)
  where the clip was clear, and dark halos round soft edges. The paper now
  follows the clip's alpha.
- **The host's OpenGL state is handed back as it was found**, the clear colour,
  the active texture unit, the textures on units 0 to 2, the program, the
  vertex array, the array buffer and both framebuffers included, and `InitGL`
  as well as each frame.
- **The first instance was slow to construct** (3.4 to 7.8 ms), because opening
  the log spawned a shell to make its folder. Now the constructor only turns
  logging on; the folder is made with `mkdir(2)` when the first line is written,
  which also fixes a home folder whose name has a quote in it.

## Browser demo

**<https://cogwheel-demo.stoatworks-labs.com/>** has both plugins on one page, every
control with its own name, group and default, and the eight presets. The ink, fade,
compose and sheet shaders are the plugin's own GLSL, spliced unedited into
`demo/shaders.js` (`demo/tools/check_shaders.py`, which `tools/verify.sh` runs, fails on
a changed character). The machine is a JavaScript port (the gear train, the crank, the
pens, and every control's mapping and display) and `demo/tools/crosscheck/` holds it to
the plugin's own C++: 1.2 million lines of pen steps, mappings and displays, identical to
the bit once the plugin's own `powf` and `logf` results are replayed into the port.
verify.sh runs that too. Frames from the page and from `cgtest` at the same settings
came out within one level of 255 on every pixel, in twelve cases on this Mac
(2026-10-28). Since v0.6.4's straight-alpha source that's no longer exactly true of
one of them: Clear Paper with Cover is 99.954% identical, with 4 pixels more than a
level out (the worst by 16), all where the alpha is tiny.

It needs WebGL2 with `EXT_color_buffer_float` and `EXT_float_blend`. The integer
controls are dropdowns, Seed stops at 99, and Export XML and Load XML aren't there,
because a web page can't write to your Documents folder. The page draws each instant
once, so v0.6.4's guard against Resolume's repeat draws isn't ported, and it shows
the source premultiplied, which is what Resolume shows once it has composited the
plugin's straight-alpha output. It's a demo, not the plugin, and the page says what it
doesn't reproduce.

## First contact

Verified 2026-08-27, the day v0.1.0 shipped, on **Resolume Arena 7.27.1 rev 15990**, on two machines:

| | macOS 26.4.1 (Apple GPU) | Windows 11 x64 (Mesa llvmpipe 26.2.0) |
| --- | --- | --- |
| loads | ✅ both bundles | ✅ both DLLs, from the CI artifact |
| registers | ✅ `Cogwheel` CW01 **category 3** (source), `Cogwheel Ink` CW02 **category 1** (effect) | ✅ identical |
| controls | ✅ 48, none over FFGL's 16-character limit | ✅ identical |
| renders | ✅ | ✅ — a different GLSL compiler entirely |
| presets | ✅ applied, **held** through live rendering, dropped to Custom on a real edit | ✅ |
| clean | ✅ no complaint in Arena's log | ✅ no complaint, and no crash dump |

The Windows half matters more than it looks: llvmpipe's GLSL compiler isn't
macOS's, so the shaders passing there is proper evidence about the shader source
rather than about one vendor's driver. It says nothing about NVIDIA or AMD, and
nothing at all about speed, because that box has no GPU.

`Cogwheel Ink` was also driven over a stock Gradient source on macOS with
`Ink from Clip` on: the pen picked up the clip's colours and drew the figure out
of them.

**v0.6.4, 2026-11-28, Resolume Arena 7.29 on macOS**, a local build driven
through Arena's REST API: both plugins load, and all eleven presets in
Resolume's own menu are listed for each and apply exactly the values
`presets/arena.json` asks for (`arena_presets.py check`, from
stoatworks-backend/resolume-presets). A contact sheet of every preset looked
right. The repeat-draw, alpha and GL-state fixes are proved in `cgtest` (below),
not by measuring Arena. v0.6.4 on Windows: in Resolume Arena 7.27.1 on software rendering, both plugins pass the fleet's Arena gate and all 22 presets are listed and recall exactly.

**OpenFX**, same day: `ofxprobe`, an independent OFX host, loads both plugins,
reports 54 parameters (OpenFX counts the page and each group as one, and a
colour as one rather than three) and renders a correct frame through the CPU
renderer, and
**DaVinci Resolve Studio 21.0.2.4 lists both under a "Stoatworks" group** in its
OpenFX library. What *hadn't* been done then was applying it to a clip inside
Resolve and looking at the result, so the CPU renderer was proven to run and not
yet proven to match the GPU one.

**Resolve's Fusion page**, 2026-10-04, Resolve Studio 21.1 on macOS: from v0.6.2
both plugins render there as tools, Cogwheel as a generator whose frames move and
Cogwheel Ink fed by a MediaIn. Earlier builds failed every render there (below).
The output there still hasn't been compared with the GPU's.

⚠️ **On macOS the bundle must go in `/Library/OFX/Plugins`, which needs an
administrator.** `~/Library/OFX/Plugins` is **silently ignored**: Resolve
reports nothing, the plugin just never appears, and the OpenFX library looks
just as it would if the plugin were broken. That's how this got misdiagnosed the
first time. `OFX_PLUGIN_PATH` works as an override if you can't write to
`/Library`.

**Resolve's Fusion page reports the frame rate on the effect but not on its clips.**
The first OpenFX builds read a clip's rate, which Fusion leaves out, and failed
every render there. Now Cogwheel asks the output clip, the source clip and then the
effect, so in Fusion the drawing machine runs at the timeline's own rate (checked at
24 and 25 fps). It assumes 24 fps, Resolve's default timeline rate, only where a
host reports no rate at all.

## Building and testing

You'll need CMake 3.15+ and a C++17 compiler. The FFGL SDK is a submodule.

```
git clone --recursive https://github.com/stoatworks-labs/cogwheel
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
cmake --install build          # into Resolume's Extra Effects folder (macOS)
```

The macOS build is universal by default. The OpenFX bundle is built alongside
and goes to `/Library/OFX/Plugins` by hand; `-DBUILD_OFX=OFF` skips it.

Everything that can be checked without a human:

```
tools/verify.sh
```

That builds universal, checks both bundles export `plugMain` and the OFX bundle
exports `OfxGetPlugin`, ad-hoc signs a copy of the OFX bundle (the failure that
never mentions the plist), and then runs the harness: 46 checks in all on this
Mac, the browser demo's and the Arena presets' included. The second half of the
Arena presets step needs the stoatworks-backend checkout, and skips (and says
so) without it.

| | |
| --- | --- |
| `cgtest --closure` | the lobe and turn counts against an independent gcd, **and** the pen actually coming home after that many turns |
| `cgtest --detail` | total ink is the same at Draft, Normal and Fine |
| `cgtest --rate` | one second of cranking is the same drawing at 24, 60 and 120 fps |
| `cgtest --beer` | two pens crossing multiply, they do not add |
| `cgtest --liveness` | the defaults keep finding fresh sheet; a mesh that is exactly true provably stops |
| `cgtest --figurefade` | turning Fade by Figure off does not lose the drawing |
| `cgtest --settle` | the frame a figure closes in puts its last stroke with that figure |
| `cgtest --blend` | an opaque pen hides, a lifting pen takes ink off, and both compose exactly with the split sheet |
| `cgtest --keepgoing` | under Keep Going a closure is not an event: the pen does not move, and nothing settles |
| `cgtest --unlessfaded` | the fade decides whether a figure closes: a lap longer than the limit is Keep Going to the letter, a shorter one is untouched, and raising the limit releases a held figure at its next homecoming |
| `cgtest --presets` | every preset draws something with structure in it |
| `cgtest --defaults` | the constructor's defaults *are* preset 1 |
| `cgtest --hosts` | presets survive all three things a host can do with a value event |
| `cgtest --config` | a look goes out through Export XML, comes back through Load XML, and is held against the host |
| `cgtest --scale` | the same preset is the same drawing at 320×180 and 1280×720 |
| `cgtest --guard` | a hostile machine leaves no NaN on the sheet |
| `cgtest --alpha` | the source writes straight alpha (Clear Paper over white is the drawing on white paper; Opacity ½ over black is half the opaque frame), and the effect's Paper from Clip is only where the clip is |
| `cgtest --glstate` | `InitGL` and every frame hand the host's GL state back as they found it, against a host state that isn't all zeros |
| `cgtest --construct` | a constructor takes microseconds, the first one in a fresh process included |
| `--repeat 3` | seven cases (four presets, Sync to a bar, Fade by Figure closing, and the effect) drawn three times a frame are the same bytes as drawn once |
| `tools/sweep.py` | every parameter changes the drawing |
| Arena presets | `presets/arena.json` matches `source/Presets.h` (`tools/arena_presets_table.py --check`), and the compiled-in XML matches `presets/arena.json` (the preset kit's `build . --check`) |

Render a frame offline:

```
./build/cgtest --out /tmp/frame.png --size 1920x1080 --frames 600 --preset 1
./build/cgtest --out /tmp/frame.png --frames 300 --preset 5 --repeat 3   # drawn as Resolume draws it
./build/cgtest --contact /tmp/presets.png --frames 900
./build/cgtest --list
```

## Diagnostics

`~/Library/Logs/cogwheel/cogwheel.YYYY-MM-DD.log` is a log file and nothing else.
There's no crash handler, because a plugin loaded into Resolume has no business
installing a process-wide signal handler. It covers the failures that all look
the same from outside ("it does nothing"): a shader that won't compile, a
sheet that wouldn't allocate, and a preset dropping back to Custom. From v0.6.4
the folder, the file and its `plugin loaded build=` line appear with the first
thing there is to log, not when the plugin is constructed. Writing the presets
into Resolume's menu logs a line saying what was written and what was left alone.

## Trademark

*Spirograph* is a registered trademark of Hasbro, Inc. This project is not
affiliated with, endorsed by, or connected to Hasbro in any way. The name is
used here only to describe the kind of machine the plugin models.

<!-- attributions:start -->
This project is built on other people's work — see [ATTRIBUTIONS.md](ATTRIBUTIONS.md).
<!-- attributions:end -->

## Licence

MIT. See [LICENSE](LICENSE).
