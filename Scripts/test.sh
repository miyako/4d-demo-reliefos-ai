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
rm -f "$ROOT/Evidence/test-results.json" "$ROOT/Evidence/reopen-results.json" "$ROOT/Evidence/reopen-mark.json"
# tool4d's exit status says nothing about test results (QUIT 4D sets none), so gate on the reports.
run() { # method report [extra flags]
	method="$1"; report="$2"; shift 2
	"$TOOL4D" --project "$P" --data "$ROOT/Data/test/test.4DD" "$@" --startup-method="$method" --skip-onstartup &
	pid=$!
	( sleep 600; kill "$pid" 2>/dev/null ) >/dev/null 2>&1 &
	guard=$!
	wait "$pid" || true
	kill "$guard" 2>/dev/null || true
	python3 -c 'import json,sys
try: r=json.load(open(sys.argv[1]))
except Exception as e: sys.exit("FAILED: no report "+sys.argv[1])
ok = r["total"]>0 and r["failed"]==0 and not r.get("errors")
print(sys.argv[2], str(r["passed"])+"/"+str(r["total"]), "ok" if ok else "FAILED", r.get("errors") or "")
sys.exit(0 if ok else 1)' "$report" "$method"
}
run TEST_Run "$ROOT/Evidence/test-results.json" --create-data
run TEST_Reopen "$ROOT/Evidence/reopen-results.json"
