#!/bin/bash
# puts a fresh test body with these legs into the Play session that is already running (no restart: ~8 s),
# side camera on it.   body.sh MangyHoundLegs
# PARTS="Head='DragonSkull', Tail=false" puts other parts on it (false: none)
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.KEEP_AI = false; _G.TEST_LEGS = \"$1\"; _G.NO_DRIVE = true; _G.TEST_PARTS = { $PARTS }; $(cat $U/srv_drive.luau)" Server >/dev/null
sleep 4
bash "$U/cmd.sh" "_G.CAM_SECONDS = 1200; _G.CAM_DIST = ${CAM_DIST:-14}; $(cat $U/cli_cam2.luau)" Place1 >/dev/null
bash "$U/qlog.sh" "GAITD\] spawned" 1 | cut -c60-240
