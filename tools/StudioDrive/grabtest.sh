#!/bin/bash
# grabtest.sh Action [frames prefix]: throws a real grab at a real enemy (Play up, KEEP_AI=true) and
# reports how the hands hold it; with a prefix, 16 frames of it on a contact sheet
U="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"
n0=$(cd "$LOCALAPPDATA/Roblox/logs"; grep -ah "CreatorOutput\] \[GW\] [CGR]" $(ls -t *Studio*.log | head -1) | wc -l)
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; _G.CAM_ANGLE = ${ANGLE:-25}; _G.CAM_DIST = 17; $(cat "$U/cli_cam2.luau")
do $(cat "$U/cli_gripwatch.luau")
end" Place1 0
bash "$U/cmd.sh" "_G.GRAB = '$1'; _G.GRAB_GAP = ${GAP:-5}; _G.GRAB_WAIT = $([ -n "$2" ] && echo 1.6 || echo 0.2); $(cat "$U/srv_grab.luau")" Server 0
[ -n "$2" ] && { rm -f "$2"_[0-9][0-9].png; powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$2" -Count 24 -EveryMs 90 -Scale 0.35 -Region "10,170,1500,790" >/dev/null; powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$2" -Out "$2.png" -Cols 4; }
for i in $(seq 1 8); do n=$(cd "$LOCALAPPDATA/Roblox/logs"; grep -ah "CreatorOutput\] \[GW\] [CGR]" $(ls -t *Studio*.log | head -1) | wc -l); [ $n -gt $n0 ] && break; sleep 1; done
( cd "$LOCALAPPDATA/Roblox/logs"; grep -ah "CreatorOutput\] \[G[RW]\]\|Script '\|Stack" $(ls -t *Studio*.log | head -1) | tail -4 | cut -c70-900 )
