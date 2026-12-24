#!/bin/bash
# every strike of the Underground ring, thrown by the player's fighter at a champion standing GAP studs off (7): how many of
# those that land touch it.   ROUNDS=2 GAP=7 bash ugstrikes.sh      (SEQS='{"LHH","HH"}' only those; BODY='{ Core = "CrystalShell", ... }' the fighter's parts; PARTS=true with "SL","ZLL".. the part combinations; Play up, KEEP_AI=true; starts the fight if there isn't one)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.UG_PARTS = ${BODY:-nil} _G.UG_CASES = {}; $(cat "$U/srv_ugthrow.luau")" Server 0 >/dev/null
for i in $(seq 1 20); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[UT\] done" && break; done
MV=nil; [ -n "$MOVE" ] && MV="\"$MOVE\"" # (MOVE=back|side|in: the champion walks that way as it is struck)
# (about 1.9 s a throw: 11 strikes, or the ones named)
N=11; [ -n "$SEQS" ] && N=$(grep -o ",\\|}" <<< "$SEQS" | wc -l)
T=$((${ROUNDS:-2} * N * 19 / 10 + 5))
# (the camera at the ring: over 160 studs off a body isn't animated, and every blow reads the same few studs short)
bash "$U/cmd.sh" "_G.CAM_HOLD = nil; _G.CAM_SECONDS = 1200; _G.CAM_ANGLE = ${ANGLE:-170}; _G.CAM_DIST = 19; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.GAP_FOR = $T $(cat "$U/cli_strikegap.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.US_MOVE = $MV _G.US_ROUNDS = ${ROUNDS:-2} _G.US_GAP = ${GAP:-7} _G.US_SEQS = ${SEQS:-nil} _G.US_PARTS = ${PARTS:-nil} $(cat "$U/srv_ugstrikes.luau")" Server 0 >/dev/null
for i in $(seq 1 $((T + 15))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[GAP\] [0-9]* blows" && break; done
bash "$U/cmd.sh" "_G.GAP_FOR = nil" Place1 0 >/dev/null
tail -n +$s "$L" | grep -a "CreatorOutput\] \[\(GAP\|US\|UT\)\]\|CreatorError" | sed 's/.*Output\] //' | { [ -n "$WORST" ] && cat || grep -v missed; } | sed 's/touching, by blow: //; s/, /\n   /g' | cut -c1-260
