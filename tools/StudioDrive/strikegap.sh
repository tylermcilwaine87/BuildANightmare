#!/bin/bash
# a real 40 s fight: do the blows that land touch what they hit ([GAP], cli_strikegap), and how it went ([PF]).  (Play up with KEEP_AI=true)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.PF_ONE = ${ONE:-false} _G.PF_STRING = ${STRING:-nil} _G.PF_KIND = \"${KIND:-Scrapling}\" $(cat "$U/srv_playfight.luau")" Server 0 >/dev/null
bash "$U/cmd.sh" "$(cat "$U/cli_strikegap.luau")" Place1 0 >/dev/null
for i in $(seq 1 55); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[GAP\] [0-9]* blows" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[GAP\]\|CreatorOutput\] \[PF\]\|CreatorError" | sed 's/.*Output\] //' | cut -c1-700
