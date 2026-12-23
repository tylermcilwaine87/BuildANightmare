#!/bin/bash
# plays the clips on the test body in one go and reports per leg: biggest swing, and slide while on
# the floor.   clipcheck.sh "Name duration [windup]" ...   (prints [CF]; windup = 0.45 of the clip, as
# the AI does)
U="$(dirname "$0")"; n=$#; list=""; total=0
for c in "$@"; do
	set -- $c
	list="$list$(awk "BEGIN{printf \"{ '$1', %g, %g, %g }, \", ${3:-$2 * 0.45}, $2, $2 + 0.8}")"
	total=$(awk "BEGIN{print $total + $2 + 0.8}")
done
bash "$U/cmd.sh" "_G.CF_N = $n; $(cat $U/cli_clipfeet.luau)" Place1 0
bash "$U/cmd.sh" "_G.CLIPS = { $list}; $(cat $U/srv_clip.luau)" Server 0
# (done when every clip has reported)
LOGS="$LOCALAPPDATA/Roblox/logs"; last=$(echo $list | grep -o "'[A-Za-z_0-9]*'" | tail -1 | tr -d "'")
for i in $(seq 1 $(awk "BEGIN{print int($total + 6)}")); do
	[ "$(bash "$U/qlog.sh" "CF\] [A-Z][A-Za-z_0-9]* |" $n | grep -c "$last |")" -ge 1 ] && [ $i -gt $(awk "BEGIN{print int($total - 4 > 0 ? $total - 4 : 0)}") ] && break; sleep 1
done
bash "$U/qlog.sh" "CF\] [A-Z]" $n | cut -c66-400
