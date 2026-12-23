#!/bin/bash
# stop Play, start it again (fresh scripts from Rojo), unlock the command bars, put the test body
# on the gait floor with the side camera on it. TEST_LEGS=<part> picks the legs; KEEP_AI=true keeps
# the companion AI. Works with Play in separate windows (Server / Place1) or in the main window with
# Client / Server tabs (newer Studio).
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
MAIN="Build A Nightmare"
F "$MAIN" 3; sleep 1
# stop (the red square; greyed out and harmless when nothing is playing)
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 196 -Y 58 -Title "$MAIN" >/dev/null
for i in $(seq 1 30); do sleep 1; n=$(powershell -NoProfile -Command "(Get-Process RobloxStudioBeta | Where-Object { \$_.MainWindowTitle -match 'Server|Place1' }).Count"); [ "$n" = "0" ] && break; done
sleep 6
F "$MAIN" 3; sleep 1
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 122 -Y 58 -Title "$MAIN" >/dev/null
# wait for the client to answer (either kind of Play)
ok=0
for i in $(seq 1 12); do
	sleep 8
	TAG="UP$RANDOM"
	bash "$U/cmd.sh" "print(\"[$TAG]\")" Place1 0 >/dev/null; sleep 1.5
	bash "$U/qlog.sh" "$TAG" 1 | grep -q "$TAG" && { ok=1; break; }
	# (a paste question in the way, or Play never started: answer it / press Play again)
	bash "$U/trust.sh" Place1 >/dev/null
	bash "$U/qlog.sh" "$TAG" 1 | grep -q "$TAG" && { ok=1; break; }
	if [ $((i % 4)) = 0 ]; then F "$MAIN" 3; sleep 1; powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 122 -Y 58 -Title "$MAIN" >/dev/null; fi
done
[ "$ok" = "1" ] && echo "client up" || echo "client NOT up"
sleep 12
bash "$U/unlock.sh" Server; bash "$U/unlock.sh" Place1
SPAWNS() { ( cd "$LOCALAPPDATA/Roblox/logs"; ls -t *.log | head -4 | xargs grep -ah "CreatorOutput\] \[GAITD\] spawned" | wc -l ); }
before=$(SPAWNS)
bash "$U/cmd.sh" "_G.KEEP_AI = ${KEEP_AI:-false}; _G.TEST_LEGS = \"${TEST_LEGS:-ScrapLegs}\"; _G.NO_DRIVE = true; $(cat $U/srv_drive.luau)" Server 0 >/dev/null
# (till the body is there, 8 s at most)
for i in $(seq 1 8); do sleep 1; [ "$(SPAWNS)" -gt "$before" ] && { sleep 1; break; }; done
F Server 6; F Place1 3; sleep 0.5
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; $(cat $U/cli_cam2.luau)" Place1 0 >/dev/null
sleep 1; bash "$U/qlog.sh" "GAITD\] spawned" 1 | cut -c60-200
