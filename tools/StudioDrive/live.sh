#!/bin/bash
# is Play running the files on disk? Rojo's server closed once and hours of "new code" would have been the old.   live.sh Gait FightAim ...
# compares each client script's length in Play with the served checkout's (MAIN=path).   (Play up)
U="$(dirname "$0")"; M="${MAIN:-$U/../../../BuildANightmare}"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
s=$(($(wc -l < "$L") + 1)); list=$(printf '"%s",' "$@")
bash "$U/cmd.sh" "for _, n in { $list } do local x = game.Players.LocalPlayer.PlayerScripts:FindFirstChild(n, true) or game.ReplicatedStorage:FindFirstChild(n, true) print('[LIVE]', n, x and #x.Source:gsub('\r', '') or 'missing') end" Place1 0 >/dev/null; sleep 1
for n in "$@"; do
	f=$(find "$M/src" -name "$n.luau" | head -1); a=$(tr -d '\r' < "$f" | wc -c); b=$(tail -n +$s "$L" | grep -a "Output\] \[LIVE\] $n " | tail -1 | tr -d '\r' | awk '{print $NF}')
	[ "$a" = "$b" ] && echo "live: $n" || echo "NOT LIVE: $n (disk $a, Play ${b:-no answer})"
done
