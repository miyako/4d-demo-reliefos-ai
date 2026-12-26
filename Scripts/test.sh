#!/bin/sh
# Compile, run acceptance tests on a fresh data file, then reopen that file.
# Usage: Scripts/test.sh   (override the runtime with TOOL4D=/path/to/tool4d)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL4D="${TOOL4D:-/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d}"
P="$ROOT/Project/ReliefOS.4DProject"
rm -f "$ROOT/Evidence/compile.json"
"$TOOL4D" --project "$P" --startup-method=DEV_Compile --dataless --skip-onstartup >/dev/null 2>&1 || true
# tool4d's exit status does not reflect the compiler result, so read the report.
python3 -c 'import json,sys
r=json.load(open(sys.argv[1]))
e=r.get("errors",[])
for x in e[:40]: print("ERR" if x.get("isError") else "warn", x.get("code",{}).get("name") if isinstance(x.get("code"),dict) else x.get("code"), x.get("lineInFile"), x.get("message"))
print("compile:", "ok" if r["success"] else "FAILED", "-", sum(1 for x in e if x.get("isError")), "errors,", sum(1 for x in e if not x.get("isError")), "warnings")
sys.exit(0 if r["success"] else 1)' "$ROOT/Evidence/compile.json"
rm -rf "$ROOT/Data/test"; mkdir -p "$ROOT/Data/test"
"$TOOL4D" --project "$P" --data "$ROOT/Data/test/test.4DD" --create-data --startup-method=TEST_Run --skip-onstartup
"$TOOL4D" --project "$P" --data "$ROOT/Data/test/test.4DD" --startup-method=TEST_Reopen --skip-onstartup
