#!/bin/bash
# plays every clip of all four bosses at once on two brainless copies of each (srv_labs, cli_bossdeep) and prints what goes
# more than 0.3 under the floor ([BD]), about 25 s.   bossdeep.sh [BossId ...]   (ONLY=Recover: just those clips; KEEP=1: the copies are up already)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
T=""; for b in "$@"; do T="$T'$b',"; done
[ -n "$KEEP" ] || { bash "$U/cmd.sh" "_G.LABS = $([ -n "$T" ] && echo "{$T}" || echo nil) $(cat "$U/srv_labs.luau")" Server 0 >/dev/null; sleep 3; }
n=$(grep -ac "CreatorOutput\] \[BD\] done" "$L"); s=$(wc -l < "$L")
bash "$U/cmd.sh" "_G.BD_ONLY = $([ -n "$ONLY" ] && echo "'$ONLY'" || echo nil) $(cat "$U/cli_bossdeep.luau")" Place1 0 >/dev/null
for i in $(seq 1 ${MAX:-80}); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[BD\] done" "$L")" -gt "$n" ] && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[BD\] [A-Z]\|CreatorError" | sed 's/.*\[BD\] //' | cut -c1-420 | sort
