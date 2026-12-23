#!/bin/bash
# a real grab by the test body with a tentacle on the named side: how near the floor it brings the enemy it holds ([SLAM]).
#   slamlow.sh Right|Left [Action] [Legs]      (Play up)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"; s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.KEEP_AI = true; _G.NO_DRIVE = true; _G.TEST_LEGS = '${3:-ScrapLegs}'; _G.TEST_PARTS = { ${1}Arm = 'ShadowTentacle' }; $(cat "$U/srv_drive.luau")" Server 0 >/dev/null; sleep 3
bash "$U/cmd.sh" "$(cat "$U/cli_slamlow.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.GRAB = '${2:-Combo_TentacleSlam}'; _G.GRAB_GAP = 5; _G.GRAB_WAIT = 0.2; $(cat "$U/srv_grab.luau")" Server 0 >/dev/null
for i in $(seq 1 14); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[SLAM\]" && break; done
echo "== tentacle on the $1"; tail -n +$s "$L" | grep -a "CreatorOutput\] \[SLAM\]\|CreatorOutput\] \[GR\]\|CreatorError" | sed 's/.*Output\] //' | cut -c1-420
