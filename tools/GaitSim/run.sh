#!/usr/bin/env bash
# Measures the Nightmare gait outside Studio (see sim.luau).
# Needs the official Luau command-line tool: https://github.com/luau-lang/luau/releases
#   LUAU=/path/to/luau.exe tools/GaitSim/run.sh
set -e
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
build="$here/build"
mkdir -p "$build"
# (outside Studio a module can't see globals set by another, so each file gets the stand-ins)
pre='local RBX = require("./rbx"); local game, Vector3, CFrame, Random, Enum, typeof = RBX.game, RBX.Vector3, RBX.CFrame, RBX.Random, RBX.Enum, RBX.typeof'
{ echo "$pre"; sed 's|require(Shared:WaitForChild("MotionProfiles"))|require("./MotionProfiles")|; s|require(script.Parent:WaitForChild("Outline"))|nil|' "$root/src/client/Controllers/Gait.luau"; } > "$build/Gait.luau"
{ echo "$pre"; cat "$here/sim.luau"; } > "$build/sim.luau"
cp "$root/src/shared/MotionProfiles.luau" "$here/rbx.luau" "$build/"
cd "$build"
"${LUAU:-luau}" sim.luau
