#!/bin/bash
# footjumps.sh Clip duration [foot]: the biggest one-frame moves of a foot in a clip, on the floor and in the air
U="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"; L=$(ls -t "$LOCALAPPDATA"/Roblox/logs/*Studio*.log | head -1)
n0=$(grep -ac "CreatorOutput\] \[FF\] $1" "$L")
bash "$U/cmd.sh" "_G.FF_FOOT = '${3:-R}'; _G.FF_FROM = 0; _G.FF_TO = $2; $(cat "$U/cli_footframes.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.CLIPS = { { '$1', $(awk "BEGIN{print $2*0.45}"), $2 } }; $(cat "$U/srv_clip.luau")" Server 0 >/dev/null
for i in $(seq 1 6); do n=$(grep -ac "CreatorOutput\] \[FF\] $1" "$L"); [ $n -gt $n0 ] && break; sleep 0.6; done; sleep 0.3
grep -ah "CreatorOutput\] \[FF\] $1" "$L" | tail -n +$((n0 + 1)) | cut -c70- | tr ' ' '\n' | grep "^[0-9.]*:" | awk -F'[:/@]' -v c="$1 ${3:-R}" '{d=sqrt(($2-x)^2+($4-z)^2); if (NR>1) { if ($3<0.05&&h<0.05) {if(d>fl){fl=d;ft=$1}} else if (d>a) {a=d;at=$1} } x=$2;z=$4;h=$3} END {printf "%s: floor %.2f at %.2f, air %.2f at %.2f (%d frames)\n", c, fl, ft, a, at, NR}'
