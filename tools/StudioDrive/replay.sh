#!/bin/bash
# stop Play, start it again (fresh scripts from Rojo), unlock both command bars, put the test
# body on the gait floor with the side camera on it. TEST_LEGS=<part> picks the legs.
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
F "Build A Nightmare" 3; sleep 1
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 216 -Y 58 -Title "Build A Nightmare" >/dev/null
for i in $(seq 1 30); do sleep 1; n=$(powershell -NoProfile -Command "(Get-Process RobloxStudioBeta | Where-Object { \$_.MainWindowTitle -match 'Server|Place1' }).Count"); [ "$n" = "0" ] && break; done
sleep 3
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 122 -Y 58 -Title "Build A Nightmare" >/dev/null
for i in $(seq 1 90); do
	sleep 1
	n=$(powershell -NoProfile -Command "(Get-Process RobloxStudioBeta | Where-Object { \$_.MainWindowTitle -match 'Place1' }).Count")
	[ "$n" = "1" ] && break
	# (the click can land while Studio is still tidying up after the stop: press Play again)
	if [ $((i % 20)) = 0 ]; then F "Build A Nightmare" 3; sleep 1; powershell -NoProfile -ExecutionPolicy Bypass -File "$U/click.ps1" -X 122 -Y 58 -Title "Build A Nightmare" >/dev/null; fi
done
sleep 25
F Place1 3; F Server 3; sleep 1
bash "$U/unlock.sh" Server; bash "$U/unlock.sh" Place1
F Server 3; sleep 0.3
bash "$U/cmd.sh" "_G.KEEP_AI = ${KEEP_AI:-false}; _G.TEST_LEGS = \"${TEST_LEGS:-ScrapLegs}\"; _G.NO_DRIVE = true; $(cat $U/srv_drive.luau)" Server 0 >/dev/null
sleep 8
F Server 6; F "Build A Nightmare" 6; F Place1 3; sleep 0.5
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; $(cat $U/cli_cam2.luau)" Place1 0 >/dev/null
sleep 1; bash "$U/qlog.sh" "GAITD\] spawned" 1 | cut -c60-200
