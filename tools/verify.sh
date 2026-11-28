#!/usr/bin/env bash
#
# Everything that can be checked without a human, in one command.
#
#     tools/verify.sh
#
# ---------------------------------------------------------------- the point
#
# Half of this file checks things the RELEASE job checks. That is deliberate,
# and it is the fleet's most expensive lesson: a check that only ever runs in
# CI, after a tag, is a check that will catch you after the tag. The bundle
# layout, the plist, the architectures and the signature can all be verified
# here in a second, and the alternative is a failed release and a force-moved
# tag.
#
# The two that have actually bitten this fleet, both while starting a new plugin
# repo by copying an old one -- which is exactly how this repo started:
#
#   * `CFBundleExecutable` carrying the PREVIOUS plugin's name, because
#     cmake/InfoOFX.plist.in was copied unchanged. Nothing fails: the bundle
#     assembles, the binary is universal, `nm` finds the entry point and a probe
#     renders a correct frame. Then codesign says "code object is not signed at
#     all" and mentions nothing about a plist.
#
#   * A macOS build that is quietly arm64-only, because CMAKE_OSX_ARCHITECTURES
#     was set after the first target existed. The build log calls that a
#     success. Only `lipo` knows.
#
set -uo pipefail

cd "$(dirname "$0")/.."

PASS=0
FAIL=0

ok()    { printf '  \033[32mok\033[0m    %s\n' "$1"; PASS=$((PASS+1)); }
bad()   { printf '  \033[31mFAIL\033[0m  %s\n' "$1"; FAIL=$((FAIL+1)); }
head_() { printf '\n\033[1m%s\033[0m\n' "$1"; }

#---------------------------------------------------------------------------
# Every shader, through a real GLSL compiler, before a host has to find out.
#
# A shader that will not compile presents to an operator as "the plugin does
# nothing", with the real message buried in the diagnostics log -- so without
# this it is caught at run time, in a host, or not at all.
#
# --target-env=opengl4.5 with -fauto-map-locations: glslc targets SPIR-V, which
# demands an explicit layout( location ) on every uniform and varying. Those are
# Vulkan rules and not GLSL ones, and without the flag every shader "fails" for
# reasons that have nothing to do with the code.
#
# glslc is optional -- `brew install shaderc` -- so a machine without it skips
# rather than fails.
#---------------------------------------------------------------------------
shaders_compile() {
    local dir bad=0 n=0 shader

    if ! command -v glslc >/dev/null 2>&1; then
        printf '   skipped: glslc not installed (brew install shaderc)\n'
        return 0
    fi

    dir="$( mktemp -d )"

    python3 - "$dir" <<'SHADERS_PY'
import re, sys, pathlib
out = pathlib.Path( sys.argv[ 1 ] )

# Where this repo keeps its GLSL. One file; if that stops being true, add to
# this list rather than letting the extraction quietly cover less of it.
FILES = [ "source/render/Shaders.cpp" ]

# Shaders the plugin assembles at run time. Mirrors vertexSource() and
# fragmentSource() in Shaders.cpp and their call sites -- a name that has moved
# is a KeyError below, not a silent skip.
ASSEMBLED = {
	"screenVertex":  [ "kConstants", "kScreenVertexBody" ],
	"inkVertex":     [ "kConstants", "kInkVertexBody" ],
	"inkFragment":   [ "kConstants", "kFragmentHelpers", "kInkFragmentBody" ],
	"fadeFragment":  [ "kConstants", "kFragmentHelpers", "kFadeFragmentBody" ],
	"sheetFragment": [ "kConstants", "kFragmentHelpers", "kSheetFragmentBody" ],
}

named, unnamed = {}, []
for f in FILES:
	text = pathlib.Path( f ).read_text()
	for m in re.finditer( r'(?:(\w+)\s*(?:\[\s*\])?\s*=\s*)?R"\((.*?)\)"', text, re.S ):
		if m.group( 1 ): named[ m.group( 1 ) ] = m.group( 2 )
		else:            unnamed.append( m.group( 2 ) )

def emit( name, body ):
	# The vertex shader is the one that writes gl_Position; everything else is a
	# fragment shader. glslc takes the stage from the extension.
	ext = ".vert" if re.search( r"\bgl_Position\s*=", body ) else ".frag"
	( out / ( name + ext ) ).write_text( body )

def piece( p ):
	if isinstance( p, int ):       return unnamed[ p ]
	if p.startswith( "#version" ): return p
	return named[ p ]

for name, parts in ASSEMBLED.items():
	emit( name, "".join( piece( p ) for p in parts ) )
SHADERS_PY

    for shader in "$dir"/*.vert "$dir"/*.frag; do
        [ -e "$shader" ] || continue
        n=$(( n + 1 ))
        if ! glslc --target-env=opengl4.5 -fauto-map-locations \
               "$shader" -o /dev/null 2>"$dir/err"; then
            printf '   %s does not compile\n' "$( basename "$shader" )"
            sed "s|$dir/||; s|^|      |" "$dir/err"
            bad=$(( bad + 1 ))
        fi
    done

    if [ "$n" -eq 0 ]; then
        # No shaders at all is a FAILURE, not a pass. It means the extraction
        # above has lost track of where this repo keeps its GLSL, and a check
        # that silently looks at nothing is worse than no check.
        printf '   no shaders were extracted -- the extraction has gone stale\n'
        rm -rf "$dir"
        return 1
    fi

    if [ "$bad" -eq 0 ]; then
        printf '   %d shaders, all compile\n' "$n"
    fi
    rm -rf "$dir"
    return "$bad"
}

#---------------------------------------------------------------------------
head_ "Shaders"
#---------------------------------------------------------------------------
if shaders_compile; then
    ok "every shader compiles"
else
    bad "a shader does not compile"
fi

# ---------------------------------------------------------------------------
head_ "Build (universal, both plugins, OFX, harness)"
# ---------------------------------------------------------------------------
# The build directory is DELETED first, and that is not belt and braces.
#
# `cmake -B build` on an existing tree re-uses the cache, and the cache is
# exactly where the architecture list and the BUILD_OFX switch live. Anyone who
# configured once with `-DCMAKE_OSX_ARCHITECTURES=arm64 -DBUILD_OFX=OFF` for a
# fast iteration loop -- which is the documented way to work in CLAUDE.md --
# leaves a tree where this script happily rebuilds, finds a single-architecture
# binary and no OFX bundle, and reports both as defects in the source.
rm -rf build

if cmake -B build -DCMAKE_BUILD_TYPE=Release >/tmp/cogwheel-configure.log 2>&1 \
   && cmake --build build -j8 >/tmp/cogwheel-build.log 2>&1; then
    ok "configured and built"
else
    bad "build failed -- see /tmp/cogwheel-build.log"
    tail -25 /tmp/cogwheel-build.log
    exit 1
fi

SRC_BIN="build/Cogwheel.bundle/Contents/MacOS/Cogwheel"
FX_BIN="build/Cogwheel Ink.bundle/Contents/MacOS/Cogwheel Ink"
OFX_BUNDLE="build/Cogwheel.ofx.bundle"
OFX_BIN="$OFX_BUNDLE/Contents/MacOS/Cogwheel.ofx"

# ---------------------------------------------------------------------------
head_ "Architectures"
# ---------------------------------------------------------------------------
# lipo, never the build log. A single-architecture build is a successful build.
for binary in "$SRC_BIN" "$FX_BIN" "$OFX_BIN"; do
    if [ ! -f "$binary" ]; then
        bad "missing: $binary"
        continue
    fi
    archs="$(lipo -archs "$binary" 2>/dev/null)"
    case "$archs" in
        *x86_64*arm64*|*arm64*x86_64*) ok "universal: $(basename "$binary") ($archs)" ;;
        *) bad "NOT universal: $(basename "$binary") ($archs)" ;;
    esac
done

# ---------------------------------------------------------------------------
head_ "Entry points"
# ---------------------------------------------------------------------------
# An OBJECT library keeps the file-scope CFFGLPluginInfo alive. In a STATIC
# archive the linker may drop it, giving a bundle that loads, exports plugMain,
# and reports that it contains no plugins -- so exporting the symbol is
# necessary and not sufficient. The host load is what settles it.
#
# The symbol table is captured and matched with `case`, so there is NO PIPELINE
# at any point. `nm -gU "$bin" | grep -q _plugMain` under `set -o pipefail`
# fails BECAUSE the symbol was found: grep -q exits at the first match, nm takes
# SIGPIPE, and pipefail propagates it. It is a race against how fast the
# producer finishes, so it bites the large OFX bundle while the identical line
# against the two smaller FFGL bundles passes, in the same run.
symbols_of() {
    nm -gU "$1" 2>/dev/null || true
}

for binary in "$SRC_BIN" "$FX_BIN"; do
    case "$(symbols_of "$binary")" in
        *_plugMain*) ok "exports plugMain: $(basename "$binary")" ;;
        *) bad "no plugMain: $(basename "$binary")" ;;
    esac
done

case "$(symbols_of "$OFX_BIN")" in
    *_OfxGetPlugin*) ok "exports OfxGetPlugin" ;;
    *) bad "no OfxGetPlugin in the OFX bundle" ;;
esac

# ---------------------------------------------------------------------------
head_ "OFX bundle layout and signing"
# ---------------------------------------------------------------------------
# This whole section exists because it went wrong once, in another repo, and
# only at release time. See the header.
plist_exec="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' \
              "$OFX_BUNDLE/Contents/Info.plist" 2>/dev/null)"
if [ "$plist_exec" = "Cogwheel.ofx" ]; then
    ok "CFBundleExecutable is Cogwheel.ofx"
else
    bad "CFBundleExecutable is '$plist_exec', not Cogwheel.ofx"
fi

if [ -f "$OFX_BUNDLE/Contents/MacOS/$plist_exec" ]; then
    ok "CFBundleExecutable matches a real binary on disk"
else
    bad "CFBundleExecutable names a file that is not there"
fi

# The exact command the release job runs, on a COPY, where it costs a second
# instead of a failed tag.
signdir="$(mktemp -d)"
cp -R "$OFX_BUNDLE" "$signdir/" 2>/dev/null
if codesign --force --sign - --timestamp=none "$signdir/$(basename "$OFX_BUNDLE")" >/dev/null 2>&1; then
    ok "ad-hoc codesign of the OFX bundle succeeds"
else
    bad "codesign fails -- this is the failure that never mentions the plist"
fi
rm -rf "$signdir"

# ---------------------------------------------------------------------------
head_ "The four-character plugin IDs"
# ---------------------------------------------------------------------------
# FFGL identifies a plugin by four characters and a host keys its saved
# compositions on them. Two plugins in one Resolume install sharing an ID is a
# composition that loads the wrong effect, so these must be unique across the
# whole fleet -- CG01 was already cartridge's when this repo started.
ids="$(grep -ohE '"[A-Z0-9]{4}",[[:space:]]*//[[:space:]]*Plugin unique ID' \
       source/SourcePlugin.cpp source/EffectPlugin.cpp 2>/dev/null \
       | grep -oE '"[A-Z0-9]{4}"' | tr -d '"' | sort)"
if [ "$ids" = "$(printf 'CW01\nCW02')" ]; then
    ok "plugin IDs are CW01 and CW02"
else
    bad "plugin IDs are '$(echo "$ids" | tr '\n' ' ')', expected CW01 and CW02"
fi

# ---------------------------------------------------------------------------
head_ "Parameter names and displays"
# ---------------------------------------------------------------------------
# FFGL truncates at sixteen characters, in the host, silently -- and it does it
# to the parameter's NAME and to its displayed VALUE alike. Anything over is a
# control an operator cannot read: issue #5 was a Nib reading "0.63% of the she".
# The display is a function of the values, so cgtest sweeps it.
if ./build/cgtest --names >/tmp/cogwheel-names.log 2>&1; then
    ok "every parameter name and display fits FFGL's 16 characters"
else
    bad "a parameter name or display is too long -- see /tmp/cogwheel-names.log"
    cat /tmp/cogwheel-names.log
fi

# ---------------------------------------------------------------------------
head_ "The invariants"
# ---------------------------------------------------------------------------
# These are the point of the harness: they turn "ink is subtractive" and "a
# closed figure stops drawing" from sentences in AGENTS.md into things a machine
# checks.
if [ -x build/cgtest ]; then
    for test in closure detail rate beer liveness figurefade settle blend keepgoing unlessfaded presets defaults hosts config scale guard alpha glstate construct; do
        log="/tmp/cogwheel-$test.log"
        if ./build/cgtest "--$test" >"$log" 2>&1; then
            ok "cgtest --$test"
        else
            bad "cgtest --$test -- see $log"
            tail -14 "$log"
        fi
    done
else
    bad "cgtest was not built"
fi

# ---------------------------------------------------------------------------
head_ "The check list"
# ---------------------------------------------------------------------------
# The list of checks lives in TWO places -- the loop just above and the
# concurrent block in .github/workflows/ci.yml -- because one runs them in
# order for a person to read and the other runs them all at once for a runner.
# A check added to one and not the other does not fail anything: CI simply
# stops running it, quietly, for ever. So they are compared.
here="$(sed -n 's/^    for test in \(.*\); do$/\1/p' tools/verify.sh | head -1 | tr ' ' '\n' | sort | tr '\n' ' ')"
there="$(sed -n 's/^          checks="\(.*\)"$/\1/p' .github/workflows/ci.yml | head -1 | tr ' ' '\n' | sort | tr '\n' ' ')"
if [ -z "$here" ] || [ -z "$there" ]; then
    bad "could not read a check list -- this comparison has gone stale"
elif [ "$here" = "$there" ]; then
    ok "verify.sh and ci.yml run the same checks"
else
    bad "verify.sh and ci.yml disagree about which checks to run"
    printf '   verify.sh: %s\n   ci.yml:    %s\n' "$here" "$there"
fi

# ---------------------------------------------------------------------------
head_ "Drawn three times a frame, as Resolume draws"
# ---------------------------------------------------------------------------
# Resolume draws each instant two or more times -- preview, output, thumbnails
# -- with SetTime repeating the same time, and anything stepped per CALL rather
# than per elapsed time runs fast under it. Until 2026-11-28 a draw at an
# unchanged time was another 1/240 s of drawing, so three draws a frame at
# 60 fps cranked the machine half as fast again as Speed said, finished a Sync
# figure before its bar line and ran the fade early. ProcessOpenGL now shows a
# repeat without advancing anything; each case is rendered once a frame and
# three times a frame (`cgtest --repeat 3`), and the two must be the same bytes.
# One case per thing that moves with time: the crank, a skip, a fade, a Sync
# rate, the figure fold-in, the overlay, and the effect.
repeat_dir="$( mktemp -d )"
repeat_case() {
    local name="$1"
    shift
    rm -f "$repeat_dir/once.png" "$repeat_dir/thrice.png"
    if ./build/cgtest --out "$repeat_dir/once.png" --size 320x180 --frames 300 "$@" >/dev/null 2>&1 \
       && ./build/cgtest --out "$repeat_dir/thrice.png" --size 320x180 --frames 300 --repeat 3 "$@" >/dev/null 2>&1 \
       && cmp -s "$repeat_dir/once.png" "$repeat_dir/thrice.png"; then
        ok "once or three times a frame, the same bytes: $name"
    else
        bad "drawn three times a frame, $name is not the single draw's picture"
    fi
}
if [ -x build/cgtest ]; then
    repeat_case "Classic Rosette" --preset 1
    repeat_case "Slipping Gear (skips, fade)" --preset 5
    repeat_case "Wet Trail (fibre tip, fade)" --preset 6
    repeat_case "Show the Gears (overlay)" --preset 8
    repeat_case "Sync to one bar" --preset 1 --set "Sync=1"
    repeat_case "Fade by Figure, figures closing" --preset 1 --set "Fade=0.6" --set "Fade by Figure=1" --set "Speed=1"
    repeat_case "the effect, Paper from Clip" --effect --preset 2 --set "Paper from Clip=1"
else
    bad "cgtest was not built"
fi
rm -rf "$repeat_dir"

# ---------------------------------------------------------------------------
head_ "Controls"
# ---------------------------------------------------------------------------
# A GLSL uniform name that does not match the C++ is silently ignored --
# glGetUniformLocation returns -1 and glUniform(-1) is a documented no-op -- so
# a control can be stone dead while everything compiles, links, loads and
# renders. Nothing else catches it. It found Centre Y on the first run.
if python3 tools/sweep.py >/tmp/cogwheel-sweep.log 2>&1; then
    ok "every parameter changes the drawing"
else
    bad "dead controls -- see /tmp/cogwheel-sweep.log"
    tail -20 /tmp/cogwheel-sweep.log
fi

# ---------------------------------------------------------------------------
head_ "Presets"
# ---------------------------------------------------------------------------
# A preset row with too FEW values is aggregate-initialised to zero and compiles
# without a word, so the row silently means something else. The static_assert in
# Cogwheel.cpp catches a wrong row *count*; only this catches a short row, and a
# fractional value in a column that holds a tooth count.
if python3 tools/check_presets.py >/tmp/cogwheel-presets.log 2>&1; then
    ok "every preset row is the full width, with whole numbers where it matters"
else
    bad "a preset row is wrong -- see /tmp/cogwheel-presets.log"
    cat /tmp/cogwheel-presets.log
fi

# ---------------------------------------------------------------------------
head_ "Browser demo"
# ---------------------------------------------------------------------------
# demo/shaders.js carries copies of source/render/Shaders.cpp, and a copy that
# drifts still draws a plausible line, so the drift has to fail here: rerun
# `python3 demo/tools/check_shaders.py --write` after changing a shader.
#
# demo/plugin.js ports the machine, the mappings, the presets and the display
# strings to JavaScript, and a port that drifts still draws a plausible
# Spirograph, so demo/tools/crosscheck/ runs the plugin's own C++ and the port
# through one scenario and requires the printouts to match to the bit. Needs
# node; about a minute and a half.
if [ -f demo/tools/check_shaders.py ]; then
    if python3 demo/tools/check_shaders.py >/tmp/cogwheel-demo-shaders.log 2>&1; then
        ok "the demo's shaders are the plugin's, character for character"
    else
        bad "the demo's shaders have drifted from source/render/Shaders.cpp -- see /tmp/cogwheel-demo-shaders.log"
        tail -14 /tmp/cogwheel-demo-shaders.log
    fi
elif [ -d demo ]; then
    bad "demo/ exists but demo/tools/check_shaders.py does not"
fi

if [ -f demo/tools/crosscheck/crosscheck.sh ]; then
    if ! command -v node >/dev/null 2>&1; then
        printf '   skipped: no node on this machine\n'
    elif bash demo/tools/crosscheck/crosscheck.sh >/tmp/cogwheel-demo-crosscheck.log 2>&1; then
        ok "the demo's port of the CPU half matches the plugin's C++ to the bit"
        sed 's/^/   /' /tmp/cogwheel-demo-crosscheck.log
    else
        bad "the demo's port has drifted from the plugin's C++ -- see /tmp/cogwheel-demo-crosscheck.log"
        tail -14 /tmp/cogwheel-demo-crosscheck.log
    fi
elif [ -d demo ]; then
    bad "demo/ exists but demo/tools/crosscheck/crosscheck.sh does not"
fi

# ---------------------------------------------------------------------------
# Resolume's own preset menu.
#
# presets/arena.json is generated from source/Presets.h by
# tools/arena_presets_table.py, and the XML CMake compiles in is built from
# presets/arena.json by stoatworks-backend/resolume-presets. Both must be
# current. The kit lives outside this repo, so a machine
# without the backend checkout skips that half.
# ---------------------------------------------------------------------------
head_ "Arena presets: Resolume's own menu matches the Preset control"
if python3 tools/arena_presets_table.py --check >/dev/null; then
    ok "presets/arena.json agrees with source/Presets.h"
else
    bad "presets/arena.json is stale against source/Presets.h: run tools/arena_presets_table.py"
fi
KIT="${ARENA_PRESETS_KIT:-$HOME/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py}"
if [ ! -f "$KIT" ]; then
    printf '  skip  presets/arena/**.xml against presets/arena.json -- no kit at %s\n' "$KIT"
elif python3 "$KIT" build . --check >/dev/null 2>&1; then
    ok "presets/arena/**.xml agrees with presets/arena.json"
else
    bad "presets/arena/**.xml is stale: run $KIT build ."
fi

# ---------------------------------------------------------------------------
printf '\n\033[1m%d passed, %d failed\033[0m\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
