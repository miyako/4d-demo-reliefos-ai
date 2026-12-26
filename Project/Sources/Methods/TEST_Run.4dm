// Deterministic acceptance tests against a fresh data file. See Scripts/test.sh.
var $report : Object:={results: []; failed: 0; startedAt: Timestamp}
var $errorLog : 4D.File:=Folder(fk logs folder).file("test-errors.log")
If ($errorLog.exists)
	$errorLog.delete()
End if
ON ERR CALL("TEST_OnError")
cs.Prefs.me.use(Folder(fk logs folder).file("test-preferences.json"))
TEST_Scenarios($report)
ON ERR CALL("")
$report.errors:=($errorLog.exists) ? Split string($errorLog.getText(); "\n"; sk ignore empty strings) : []
$report.total:=$report.results.length
$report.passed:=$report.total-$report.failed
$report.version:=Application version
Folder("/PACKAGE/Evidence").create()
File("/PACKAGE/Evidence/test-results.json").setText(JSON Stringify($report; *))
LOG EVENT(Into system standard outputs; "ReliefOS tests: "+String($report.passed)+"/"+String($report.total)+" passed\n")
QUIT 4D  // tool4d sets no exit status from here: Scripts/test.sh reads the report
