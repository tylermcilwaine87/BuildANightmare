#!/bin/bash
# usage: qlog.sh TAG [n]  - tagged CreatorOutput lines + script errors from the last 4 logs
cd "$LOCALAPPDATA/Roblox/logs"
for f in $(ls -t *.log | head -4); do grep -a -h "CreatorOutput\|FLog::Output" "$f" | grep -a "\[$1\]\|Stack\|Script '\|error\|Error" | grep -a -v "^.*> local" ; done | sort | tail -${2:-20} | cut -c1-400
