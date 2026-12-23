#!/bin/bash
# films idle habits (IdlePoses) one after another on a named body.   habitreel.sh out body angle count ms RustyClaw ShadowTentacle_Left ...
U="$(dirname "$0")"; o=$1 b=$2 a=$3 n=$4 ms=$5; shift 5; L=""; for h in "$@"; do L="$L'$h',"; done
bash "$U/cmd.sh" "_G.BODY='$b' _G.CAM_HOLD=true _G.CAM_SECONDS=1200 _G.CAM_ANGLE=$a _G.CAM_DIST=${CAM_DIST:-14} _G.CAM_LOOK=0 _G.CAM_UP=2.5; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null; sleep 0.5
bash "$U/cmd.sh" "local m = workspace:FindFirstChild('$b', true) local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
local g = game.Players.LocalPlayer.PlayerGui:FindFirstChild('ReelLabel') or Instance.new('ScreenGui') g.Name = 'ReelLabel' g.IgnoreGuiInset = true g.Parent = game.Players.LocalPlayer.PlayerGui g.Enabled = true
local x = g:FindFirstChild('T') or Instance.new('TextLabel') x.Name = 'T' x.Size = UDim2.fromScale(0.6, 0.07) x.Position = UDim2.fromScale(0.2, 0.75) x.BackgroundTransparency = 1 x.TextScaled = true x.TextColor3 = Color3.new(1, 1, 1) x.TextStrokeTransparency = 0 x.Parent = g
task.spawn(function() task.wait(1.2) for _, h in { $L } do x.Text = h m:SetAttribute('PlayHabit', 'Idle_' .. h) task.wait(P.Common['Idle_' .. h].Duration + 0.1) end x.Text = '' end)" Place1 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "${o}_" -Count "$n" -EveryMs "$ms" -DelayMs 60 -Title Place1 -Scale 0.33 -Region "300,170,900,640" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "${o}_" -Out "$o.png" -Cols 6 >/dev/null
