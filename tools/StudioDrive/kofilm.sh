#!/bin/bash
# films the test body being finished off (srv_ko.luau).  kofilm.sh out-prefix straight|heavy|upper|burn
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.KO = '$2'; task.spawn(function() $(cat "$U/srv_ko.luau") end)" Server >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1_$2_" -Count 28 -EveryMs 130 -Title Place1 -Scale 0.3 -Region "${REGION:-350,200,850,640}" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1_$2_" -Out "$1_$2.png" -Cols 7 >/dev/null
sleep 1; bash "$U/qlog.sh" "KO\]" 1 | cut -c60-420
