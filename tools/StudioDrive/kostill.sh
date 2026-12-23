#!/bin/bash
# how still a beaten body lies.   PARTS=.. kostill.sh Legs
U="$(dirname "$0")"
bash "$U/cmd.sh" "_G.KEEP_AI = false; _G.TEST_LEGS = \"$1\"; _G.NO_DRIVE = true; _G.TEST_PARTS = { $PARTS }; $(cat $U/srv_drive.luau)" Server >/dev/null; sleep 3
bash "$U/cmd.sh" "_G.KO_LABEL = '$1'; task.spawn(function() $(cat "$U/srv_kostill.luau") end)" Server >/dev/null; sleep 3.6
