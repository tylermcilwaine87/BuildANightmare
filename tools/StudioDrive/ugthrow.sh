#!/bin/bash
# ugthrow.sh ["hit guard slip bot"] [frames prefix]: HEAVY THROW in a real Underground champion fight (Play
# up, KEEP_AI=true). Starts the fight if there isn't one, throws once per case, prints what each did
# ([UT]) and how the hands held it ([GW]); with a prefix, frames of the first case on a contact sheet
U="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"
L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
count() { grep -ac "CreatorOutput\] \[UT\] done" "$L"; }
wait_done() { for i in $(seq 1 "$2"); do [ "$(count)" -gt "$1" ] && return; sleep 1; done; echo "timed out"; }
n=$(count)
bash "$U/cmd.sh" "_G.UG_CASES = {}; $(cat "$U/srv_ugthrow.luau")" Server 0
wait_done "$n" 16
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; _G.CAM_ANGLE = ${ANGLE:-25}; _G.CAM_DIST = 19; $(cat "$U/cli_cam2.luau")
do $(cat "$U/cli_gripwatch.luau")
end" Place1 0
list=$(for c in ${1:-hit guard slip bot}; do printf "'%s'," "$c"; done)
n=$(count)
bash "$U/cmd.sh" "_G.UG_CASES = { $list }; $(cat "$U/srv_ugthrow.luau")" Server 0
if [ -n "$2" ]; then
  rm -f "$2"_[0-9][0-9].png
  powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$2" -Count 40 -EveryMs 100 -Scale 0.35 -Region "10,170,1500,790" >/dev/null
  powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$2" -Out "$2.png" -Cols 6
fi
wait_done "$n" 30
grep -a "CreatorOutput\] \[\(UT\|GW\)\]\|Script '\|Stack" "$L" | tail -9 | cut -c70-900
