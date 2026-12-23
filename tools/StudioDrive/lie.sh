#!/bin/bash
# how each boss named lies when it is floored, all four ways.   lie.sh ScrapTitan MirrorWarden mine ...   (~20 s each)
U="$(dirname "$0")"; L="$LOCALAPPDATA/Roblox/logs/$(ls -t "$LOCALAPPDATA/Roblox/logs" | grep Studio | head -1)"
for b in "$@"; do
	n=$(grep -ac "CreatorOutput\] \[LIE\] done" "$L")
	if [ "$b" = mine ]; then bash "$U/cmd.sh" "_G.LIE_MINE=true $(cat "$U/srv_lie.luau")" Server 0 >/dev/null
	else bash "$U/cmd.sh" "_G.LIE_MINE=nil _G.WALK=nil _G.BOSS='$b' $(cat "$U/srv_titan.luau") task.wait(1) $(cat "$U/srv_lie.luau")" Server 0 >/dev/null; fi
	for i in $(seq 1 30); do sleep 1; [ "$(grep -ac "CreatorOutput\] \[LIE\] done" "$L")" -gt "$n" ] && break; done
done
grep -a "CreatorOutput\] \[LIE\] [A-Z]" "$L" | tail -$(( $# * 4 )) | cut -c70-260
