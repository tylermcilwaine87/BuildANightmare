#!/bin/bash
# plays each clip on the test body with the leg watch running: clipcheck.sh "Name windup duration" ...
U="$(dirname "$0")"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
n=$#
for c in "$@"; do
	set -- $c
	F Place1 3
	bash "$U/cmd.sh" "_G.RW_LABEL = \"$1\"; _G.WATCH_SECONDS = $3 + 3.5; $(cat $U/cli_reactwatch.luau)" Place1 0 >/dev/null
	F Server 3; sleep 0.2
	bash "$U/cmd.sh" "_G.CLIPS = { { \"$1\", $2, $3 } }; $(cat $U/srv_clip.luau)" Server 0 >/dev/null
	F Server 6; F Place1 3
	sleep $(awk "BEGIN{print $3 + 4}")
done
bash "$U/qlog.sh" "RW\] [A-Z]" $n | cut -c66-400
