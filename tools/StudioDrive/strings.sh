#!/bin/bash
# the creature throws each of these strings in turn, 8 s each, at one enemy that doesn't die: how many of each blow touch it.
#   strings.sh Combo_GroundBreaker Gym_ComboA ...      (Play up with KEEP_AI=true; the body needs the parts the strings do; WORST=1: every miss too)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
list=$(printf '"%s",' "$@"); T=$(($# * ${EACH:-8}))
bash "$U/cmd.sh" "_G.PF_ONE = true _G.PF_KIND = \"${KIND:-Scrapling}\" _G.PF_STRING = nil _G.PF_EACH = ${EACH:-8} _G.PF_STRINGS = {$list} $(cat "$U/srv_playfight.luau")" Server 0 >/dev/null
bash "$U/cmd.sh" "_G.GAP_FOR = $T $(cat "$U/cli_strikegap.luau")" Place1 0 >/dev/null
for i in $(seq 1 $((T + 15))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[GAP\] [0-9]* blows" && break; done
bash "$U/cmd.sh" "_G.PF_STRINGS = nil _G.PF_ONE = nil" Server 0 >/dev/null; bash "$U/cmd.sh" "_G.GAP_FOR = nil" Place1 0 >/dev/null
tail -n +$s "$L" | grep -a "CreatorOutput\] \[GAP\]\|CreatorError" | sed 's/.*Output\] //' | { [ -n "$WORST" ] && cat || grep -v missed; } | sed 's/touching, by blow: //; s/, /\n   /g' | cut -c1-260
