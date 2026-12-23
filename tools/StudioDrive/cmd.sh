#!/bin/bash
# usage: cmd.sh "lua code" [TitlePrefix] [Index]  -> runs it in that Studio window's command bar
# For Place1 (client) / Server the code refuses to run on the wrong side or in edit mode (Team Create!), and says it ran: no word
# within 3 s = it never landed there, so it is sent again (3 tries). It never runs twice.
U="$(dirname "$0")"; T="${2:-Build A Nightmare}"; I="${3:-0}"
send() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/run.ps1" -File "$U/_cmd.luau" -Title "$T" -Index "$I"; }
if [ "$T" != "Place1" ] && [ "$T" != "Server" ]; then printf '%s' "$1" > "$U/_cmd.luau"; send; exit; fi
[ "$T" = "Server" ] && SIDE=IsServer || SIDE=IsClient
ID="RAN$RANDOM$RANDOM"
{ printf 'if not game:GetService("RunService"):IsRunning() or not game:GetService("RunService"):%s() or _G.%s then print("[%s]", "wrong side or again") return end _G.%s = true print("[%s]", "ok")\n' $SIDE $ID $ID $ID $ID; printf '%s' "$1"; } > "$U/_cmd.luau"
LOGS="$LOCALAPPDATA/Roblox/logs"
for try in 1 2 3; do
	send
	for i in 1 2 3 4 5 6; do
		( cd "$LOGS"; ls -t *.log | head -4 | xargs grep -aqh "CreatorOutput\] \[$ID\] ok" ) && exit 0
		sleep 0.5
	done
	echo "not on $T yet (try $try): $(bash "$U/trust.sh" "$T" | tail -1)" # (Studio asks once per Play whether pasted code is trusted)
done
echo "FAILED on $T"; exit 1
