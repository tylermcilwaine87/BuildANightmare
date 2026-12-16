#!/bin/bash
# plays each clip on the test body and reports per leg: biggest swing, and slide while on the floor
#   clipcheck.sh "Name duration" ...      (prints [CF]; played at game speed: windup = 0.45 of the clip, as the AI does)
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
n=$#
for c in "$@"; do
	set -- $c
	F Place1 3
	bash "$U/cmd.sh" "$(cat $U/cli_clipfeet.luau)" Place1 0 >/dev/null
	sleep 0.5
	F Server 3; sleep 0.2
	bash "$U/cmd.sh" "_G.CLIPS = { { \"$1\", ${3:-$2 * 0.45}, $2 } }; $(cat $U/srv_clip.luau)" Server 0 >/dev/null
	F Server 6; F Place1 3
	sleep $(awk "BEGIN{print $2 + 2}")
done
sleep 1
bash "$U/qlog.sh" "CF\] [A-Z]" $n | cut -c66-400
