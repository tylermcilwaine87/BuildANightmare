#!/bin/bash
# the biggest one-frame turns of what the floor step lifts, and of the ankles, in the boss clips that go to the floor (cli_bosssnap, [SNAP]), about 20 s
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
[ -n "$KEEP" ] || { bash "$U/cmd.sh" "_G.LABS = nil $(cat "$U/srv_labs.luau")" Server 0 >/dev/null; sleep 3; }
n=$(grep -ac "CreatorOutput\] \[SNAP\] done" "$L"); s=$(wc -l < "$L")
bash "$U/cmd.sh" "_G.SNAP = { MirrorWarden = { 'Combo3', 'Kaleidoscope', 'ShardLance', 'MirroredStrike', 'Slam', 'Death' }, AbyssalMaw = { 'AbyssPools', 'TentacleSlam', 'Devour', 'Inhale', 'Recover', 'Broken', 'Death' }, ScrapTitan = { 'ScrapQuake', 'MagnetUppercut', 'Recover', 'Death' }, StormBeast = { 'ThunderMaul', 'RollingThunder', 'StormCharge', 'Death' } } $(cat "$U/cli_bosssnap.luau")" Place1 0 >/dev/null
for i in $(seq 1 45); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[SNAP\] done" "$L")" -gt "$n" ] && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[SNAP\] [A-Z]\|CreatorError" | sed 's/.*\[SNAP\] //' | sort
