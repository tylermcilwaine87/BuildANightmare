#!/bin/bash
# a chained string: clip A, clip B cutting into its recovery; how fast the joints turn at each
# hand-off (cli_snapwatch). CLIPS = luau table for srv_clip; CHECK = a string that must be in the
# running client's NightmareAnimator (Rojo's plugin can drop: stale code). [noreplay] to reuse Play.
U="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"
F() { powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$1" -Show $2 >/dev/null; }
[ "$1" = "noreplay" ] || bash "$U/replay.sh" 2>&1 | tail -1
TAG="CT$RANDOM"
F Server 3
bash "$U/cmd.sh" "task.delay(9, function()
_G.CLIPS = ${CLIPS:-{ { 'Combo_BrutalBoxer', 1.08, 2.4, 1.9 \}, { 'Combo_PerfectCounter', 0.855, 1.9 \} \}}
$(cat "$U/srv_clip.luau")
end)" Server 0 >/dev/null
F Place1 1
bash "$U/cmd.sh" "for _, s in game.Players.LocalPlayer.PlayerScripts:GetDescendants() do if s.Name == 'NightmareAnimator' then print('[$TAG] fresh', s.Source:find('${CHECK:-believable speed}', 1, true) ~= nil) end end
_G.SW_SECONDS = ${SECS:-8}; _G.SW_LABEL = '$TAG'; $(cat "$U/cli_snapwatch.luau")" Place1 0 >/dev/null
# (done as soon as the line is there)
cd "$LOCALAPPDATA/Roblox/logs"
for i in $(seq 1 $(( ${SECS:-8} + 6 ))); do sleep 1; f=$(ls -t *.log | head -3 | xargs grep -al "CreatorOutput\] \[SW\] $TAG" 2>/dev/null | head -1); [ -n "$f" ] && break; done
ls -t *.log | head -3 | xargs grep -ah "CreatorOutput\] \[$TAG\]\|CreatorOutput\] \[SW\] $TAG" | cut -c60-800
