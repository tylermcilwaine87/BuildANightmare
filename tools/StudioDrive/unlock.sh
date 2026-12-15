#!/bin/bash
# a fresh Play window: run one line so Studio asks its paste question, answer it, run it
U="$(dirname "$0")"; T="$1"; TAG="UNLOCK$RANDOM"
powershell -NoProfile -ExecutionPolicy Bypass -File "$U/focus.ps1" -Which "$T" -Show 3 >/dev/null; sleep 1
bash "$U/cmd.sh" "print(\"[$TAG]\")" "$T" 0 >/dev/null; sleep 1
bash "$U/trust.sh" "$T"
bash "$U/cmd.sh" "print(\"[$TAG]\")" "$T" 0 >/dev/null; sleep 1.5
if bash "$U/qlog.sh" "$TAG" 1 | grep -q "$TAG"; then echo "unlocked $T"; exit 0; fi
# (second try: the dialog came up late or the window moved)
sleep 1
bash "$U/trust.sh" "$T"
bash "$U/cmd.sh" "print(\"[$TAG]\")" "$T" 0 >/dev/null; sleep 1.5
bash "$U/qlog.sh" "$TAG" 1 | grep -q "$TAG" && echo "unlocked $T (2nd try)" || echo "NOT unlocked $T"
