#!/bin/bash
# plays clips on the test body (client side) and tiles 20 frames of each.   kicksheet.sh out-folder "Name duration windup" ...
U="$(dirname "$0")"; OUT="$1"; shift
for c in "$@"; do
	set -- $c
	rm -f "$OUT/$1"[0-9][0-9].png
	bash "$U/cmd.sh" "_G.CLIP = { '$1', $3, $2 }; _G.CLIP_WAIT = 2; $(cat $U/cli_clip.luau)" Place1 0 >/dev/null
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$OUT/$1" -Count 20 -EveryMs 80 -Title Place1 -Scale 0.36 -Region "250,150,1000,690" >/dev/null
	powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$OUT/$1" -Out "$OUT/$1_sheet.png" -Cols 5 >/dev/null
done
