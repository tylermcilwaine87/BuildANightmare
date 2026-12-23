#!/bin/bash
# drives the test body through walk, run, sprint, stop, circle, stand and jump while measuring its feet
# (~40 s), a burst of frames of the run on the way if given a prefix.   gaitrun.sh [frames-prefix]
U="$(dirname "$0")"
DONES() { ( cd "$LOCALAPPDATA/Roblox/logs"; ls -t *.log | head -2 | xargs grep -ah "CreatorOutput\] \[GAITM2\] done" | wc -l ); }
before=$(DONES)
bash "$U/cmd.sh" "$(cat $U/srv_drive2.luau)" Server >/dev/null
bash "$U/cmd.sh" "_G.MEASURE_SECONDS = 34; $(cat $U/cli_measure2.luau)" Place1 >/dev/null
if [ -n "$1" ]; then
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1" -Count 12 -EveryMs 80 -Title Place1 -Scale 0.42 -Region "250,150,1000,690" -DelayMs 1500 >/dev/null
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1" -Out "$1_sheet.png" -Cols 4 >/dev/null
fi
# (several lines share a timestamp, so "done" is not always the last)
for i in $(seq 1 40); do [ "$(DONES)" -gt "$before" ] && break; sleep 0.7; done; sleep 0.5
bash "$U/qlog.sh" "GAITM2\]" 8 | grep fps | cut -c75-260
