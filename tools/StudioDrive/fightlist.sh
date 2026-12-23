#!/bin/bash
# a real fight in which the boss uses the named attacks in turn: when each hit landed on the player and on their Nightmare (N) ([FIGHT]).
#   fightlist.sh BossId seconds Attack [Attack ...]      (needs replay with KEEP_AI=true; STILL=true: the Nightmare is held where it stands; PIN=1.5: the player is put that far past the arena's Radius, back to the wall)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
id="$1"; t="$2"; shift 2; A=""; for a in "$@"; do A="$A'$a',"; done
s=$(($(wc -l < "$L") + 1))
bash "$U/cmd.sh" "_G.BOSS='$id' _G.ATTACKS={$A} _G.FIGHT_TIME=$t _G.KILL_IN=nil _G.STILL=${STILL:-nil} _G.PIN=${PIN:-nil} $(cat "$U/srv_fight.luau")" Server 0 >/dev/null
for i in $(seq 1 $((t + 14))); do sleep 1; tail -n +$s "$L" | grep -aq "CreatorOutput\] \[FIGHT\] killed" && break; done
tail -n +$s "$L" | grep -a "CreatorOutput\] \[FIGHT\]\|CreatorError" | grep -v "\[FIGHT\] killed" | sed 's/.*\[FIGHT\] //' | cut -c1-200
