#!/bin/sh
# Runs ReliefOS in the full 4D application to make live API calls, sample PDFs and screenshots.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${FOURD_APP:-/Applications/4D 21.3 LTS (100719)/4D.app}"
mkdir -p "$ROOT/Data/capture" "$ROOT/Evidence" "$ROOT/docs/screenshots"; find "$ROOT/Data/capture" -mindepth 1 -delete
rm -f "$ROOT/Evidence/capture-errors.log" "$ROOT/Evidence/capture-done.txt" "$ROOT"/docs/screenshots/*.png
open -g -n -a "$APP" --args --project "$ROOT/Project/ReliefOS.4DProject" --data "$ROOT/Data/capture/data.4DD" --create-data --skip-onstartup --startup-method=DEV_Capture
i=0; while [ $i -lt 60 ] && [ ! -f "$ROOT/Evidence/capture-done.txt" ]; do sleep 4; i=$((i+1)); done
ls "$ROOT/docs/screenshots"
if [ ! -f "$ROOT/Evidence/capture-done.txt" ]; then
	# Stop only the instance started above: the one holding this capture data file.
	pkill -f "$ROOT/Data/capture/data.4DD" || true
	echo "FAILED: capture timed out"; exit 1
fi
if [ -f "$ROOT/Evidence/capture-errors.log" ]; then echo ERRORS; cut -c1-300 "$ROOT/Evidence/capture-errors.log" | sort | uniq -c | head -30; exit 1; fi
echo DONE
