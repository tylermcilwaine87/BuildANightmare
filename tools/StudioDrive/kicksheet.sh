#!/bin/bash
# plays clips on the test body (client side) and tiles 20 frames of each.   kicksheet.sh out-folder "Name duration windup" ...
U="$(dirname "$0")"; OUT="$1"; shift
S="${SCALE:-0.36}"; EV="${EVERY:-80}"; N="${COUNT:-20}"
for c in "$@"; do
	set -- $c
	rm -f "$OUT/$1"[0-9][0-9].png
	bash "$U/cmd.sh" "_G.CLIP = { '$1', $3, $2 }; _G.CLIP_WAIT = ${WAIT:-1.6}; $(cat $U/cli_clip.luau)" Place1 0 >/dev/null
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$OUT/$1" -Count $N -EveryMs $EV -Title Place1 -Scale $S -Region "250,150,1000,690" >/dev/null
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$OUT/$1" -Out "$OUT/$1_sheet.png" -Cols ${COLS:-5} >/dev/null
done
