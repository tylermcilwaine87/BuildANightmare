#!/bin/bash
# starts an Underground champion fight and finishes a fighter off, filmed.   ugkofilm.sh out-prefix bot|mine [burn] [corner]   (Play up, KEEP_AI=true)
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.UG_CASES = {}; $(cat "$U/srv_ugthrow.luau")" Server 0 >/dev/null; sleep 11
B="_G.BODY = nil"; [ "$2" = "bot" ] && B="for _, x in workspace:GetDescendants() do if x:IsA('Model') and x.Name:find('^Champion_') then _G.BODY = x.Name end end"
MOVE="for _, x in workspace:GetDescendants() do if x:IsA('Model') and x:GetAttribute('OwnerUserId') == game.Players.LocalPlayer.UserId and x:GetAttribute('UGFighter') then x:GetAttributeChangedSignal('TestMove'):Connect(function() for _ = 1, 12 do x:PivotTo(x:GetAttribute('TestMove')) task.wait() end end) end end"
bash "$U/cmd.sh" "$MOVE $B _G.CAM_SECONDS=12 _G.CAM_FLOOR=true _G.CAM_ANGLE=20 _G.CAM_DIST=17 _G.CAM_LOOK=1 _G.CAM_UP=3 _G.CAM_HOLD=true; $(cat "$U/cli_cam2.luau")" Place1 0 >/dev/null
bash "$U/cmd.sh" "_G.UGKO_WAIT = 2.5 _G.UGKO_WHO = '$2' _G.UGKO_MID = $([[ "$*" = *corner* ]] && echo false || echo nil) _G.UGKO_BURN = $([[ "$*" = *burn* ]] && echo true || echo nil); $(cat "$U/srv_ugko.luau")" Server 0 >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/burst.ps1" -Out "$1_" -Count 36 -EveryMs 150 -Title Place1 -Scale 0.3 -Region "250,150,1000,690" >/dev/null
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/contact.ps1" -Prefix "$1_" -Out "$1.png" -Cols 6 >/dev/null
