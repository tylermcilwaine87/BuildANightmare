#!/bin/bash
# films a list of clips back to back in ONE take on the test body (or _G.BODY) and tiles it: much quicker
# than kicksheet.sh, and nothing is missed.   [EVERY=90] [COLS=12] reel.sh out-prefix "Name duration windup" ...
# Each clip starts on a flash-free mark: the frame numbers it covers are printed.
U="$(dirname "$0")"; OUT="$1"; shift
EV="${EVERY:-90}"; GAP="${GAP:-0.25}"; list=""; total=0
for c in "$@"; do
	set -- $c
	list="$list{ '$1', $3, $2 }, "
	total=$(awk "BEGIN{print $total + $2 + $GAP}")
done
N=$(awk "BEGIN{print int(($total + 1.6) * 1000 / $EV)}")
bash "$U/cmd.sh" "_G.REEL = { $list}; _G.REEL_GAP = $GAP; _G.REEL_ID = (_G.REEL_ID or 0) + 1; $(cat "$U/cli_reel.luau")" Place1 0 >/dev/null
rm -f "${OUT:?}"_f[0-9]*.png
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "${OUT}_f" -Count $N -EveryMs $EV -Title Place1 -Scale "${SCALE:-0.24}" -Region "${REGION:-250,150,1000,690}"
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "${OUT}_f" -Out "${OUT}_reel.png" -Cols ${COLS:-12} >/dev/null
bash "$U/qlog.sh" "REEL\]" $(echo "$list" | grep -o "{" | wc -l) | cut -c60-200
