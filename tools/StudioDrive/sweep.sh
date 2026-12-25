#!/bin/bash
# cli_sweep.luau on every Lab_ body at once.   sweep.sh "^UG_[JCHUOLBS]" "^Slip" ...
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
n=$(grep -ac "CreatorOutput\] \[SWEEP\] done" "$L"); s=$(wc -l < "$L"); P=""; for p in "$@"; do P="$P'$p',"; done
bash "$U/cmd.sh" "$(cat "$U/hulls.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.SWEEP_HANDS=${HANDS:-false} _G.SWEEP={$P} $(cat "$U/cli_sweep.luau")" Place1 0 >/dev/null
for i in $(seq 1 ${MAX:-100}); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[SWEEP\] done" "$L")" -gt "$n" ] && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[SWEEP\] Lab\|CreatorError" | cut -c78-700 | sort
