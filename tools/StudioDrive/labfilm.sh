#!/bin/bash
# films the lab boss (srv_titan.luau) doing something set off on the client, 24 frames.
#   labfilm.sh out-prefix every-ms "client Luau, m = the boss"     (runs WAIT s after the command: 1)
U="$(dirname "$0")"; rm -f "$1"[0-9][0-9].png
bash "$U/cmd.sh" "local m = workspace:FindFirstChild('LabBoss'); task.delay(${WAIT:-1}, function() $3 end)" Place1 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1" -Count 24 -EveryMs $2 -Title Place1 -Scale 0.3 -Region "250,150,1000,690" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1" -Out "$1_sheet.png" -Cols 6 >/dev/null
