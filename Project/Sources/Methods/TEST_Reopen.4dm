// Second process on the same data file: what was written must still be there and still reconcile.
var $report : Object:={results: []; failed: 0; startedAt: Timestamp}
ON ERR CALL("TEST_OnError")
var $mark : Object:=JSON Parse(File("/PACKAGE/Evidence/reopen-mark.json").getText())
TEST_Check($report; "reopen: request count unchanged"; ds.AidRequest.all().length=$mark.requests; String(ds.AidRequest.all().length))
TEST_Check($report; "reopen: stock ledger total unchanged"; ds.StockMovement.all().sum("qty")=$mark.units; String(ds.StockMovement.all().sum("qty")))
TEST_Check($report; "reopen: distribution records unchanged"; ds.DistributionRecord.all().length=$mark.records; String(ds.DistributionRecord.all().length))
TEST_Check($report; "reopen: issued document reprints from its snapshot"; ds.IssuedDoc.query("number = :1"; $mark.document).first().snapshot=$mark.snapshot; $mark.document)
TEST_Check($report; "reopen: seeding again changes nothing"; cs.Seeder.new(!2026-12-26!).run().skipped=True; "")
TEST_Check($report; "reopen: reference numbers continue"; ds.Counter.query("key = :1"; "RQ").first().value=$mark.requests; "")
$report.total:=$report.results.length
$report.passed:=$report.total-$report.failed
File("/PACKAGE/Evidence/reopen-results.json").setText(JSON Stringify($report; *))
LOG EVENT(Into system standard outputs; "ReliefOS reopen: "+String($report.passed)+"/"+String($report.total)+" passed\n")
QUIT 4D(($report.failed=0) ? 0 : 1)
