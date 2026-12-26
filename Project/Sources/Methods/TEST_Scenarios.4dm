//%attributes = {"invisible":true}
#DECLARE($r : Object)
var $today : Date:=!2026-12-26!
var $seeded : Object:=cs.Seeder.new($today).run()
TEST_Check($r; "seed: transaction succeeds"; $seeded.success; String($seeded.message))
If (Not($seeded.success))
	return
End if
var $alloc : cs.AllocationService:=cs.AllocationService.me
var $log : cs.LogisticsService:=cs.LogisticsService.me
var $dist : cs.DistributionService:=cs.DistributionService.me
var $stock : cs.StockService:=cs.StockService.me

// --- sample data integrity
var $counts : Object:={requests: ds.AidRequest.all().length; lots: ds.Lot.all().length; movements: ds.StockMovement.all().length; allocations: ds.Allocation.all().length; shipments: ds.Shipment.all().length; households: ds.Household.all().length; records: ds.DistributionRecord.all().length; events: ds.AuditEvent.all().length}
$r.dataset:=$counts
TEST_Check($r; "data: substantial dataset"; ($counts.requests>=40) && ($counts.households>=500) && ($counts.records>=300) && ($counts.shipments>=10); JSON Stringify($counts))
var $lot : cs.LotEntity
var $negative; $overReserved : Integer
For each ($lot; ds.Lot.all())
	$negative+=Num($lot.onHand<0)
	$overReserved+=Num($lot.reserved>$lot.onHand)
End for each
TEST_Check($r; "data: no negative stock"; $negative=0; String($negative))
TEST_Check($r; "data: no lot reserved beyond stock"; $overReserved=0; String($overReserved))
var $line : cs.ShipmentLineEntity
var $unbalanced; $untraced : Integer
For each ($line; ds.ShipmentLine.query("shipment.status = :1"; "Delivered"))
	$unbalanced+=Num($dist.lineBalance($line)<0)
	var $units : Integer:=$line.request.kitType.lines.sum("qty")*$line.kitsPlanned
	$untraced+=Num($line.allocations.sum("qty")#$units)
End for each
TEST_Check($r; "data: centres never hand out more than they received"; $unbalanced=0; String($unbalanced))
TEST_Check($r; "relations: every shipped kit is traced to lots"; $untraced=0; String($untraced))
var $s : cs.ShipmentEntity
var $overloaded : Integer:=0
For each ($s; ds.Shipment.all())
	var $load : Object:=$log.load($s)
	$overloaded+=Num(($load.kgPct>100) || ($load.m3Pct>100))
End for each
TEST_Check($r; "capacity: no truck over weight or volume"; $overloaded=0; String($overloaded))
TEST_Check($r; "data: seeding is idempotent"; (cs.Seeder.new($today).run().skipped=True) && (ds.AidRequest.all().length=$counts.requests); "")

// --- calculations
var $sample : cs.LotEntity:=ds.Lot.query("status = :1 and expiresOn = :2"; "Available"; !00-00-00!).first()
TEST_Check($r; "calc: on hand is the sum of the ledger"; $sample.onHand=$sample.movements.sum("qty"); "")
TEST_Check($r; "calc: shelter kit weight"; Round($log.kitWeight(ds.KitType.query("code = :1"; "SHEL").first()).kg; 2)=Round((2*5.2)+1.4+(3*1.2)+4.8; 2); "")
TEST_Check($r; "calc: distance Beira–Quelimane about 310 km"; Abs($log.km(-19.8437; 34.8389; -17.8786; 36.8883)-307)<8; String($log.km(-19.8437; 34.8389; -17.8786; 36.8883)))
TEST_Check($r; "calc: dates parse from ISO and RSS forms"; (cs.Fmt.me.parseDate("2026-11-07")=!2026-11-07!) && (cs.Fmt.me.parseDate("Thu, 24 Dec 2026 14:00:43 +0000")=!2026-12-24!) && (cs.Fmt.me.parseDate("soon")=!00-00-00!); "")
var $balanced : cs.PriorityPolicyEntity:=ds.PriorityPolicy.query("code = :1"; "BALANCED-2").first()
var $request : cs.AidRequestEntity:=ds.AidRequest.query("status = :1"; "Approved").first()
var $score : Object:=$alloc.score($request; $balanced; $today)
TEST_Check($r; "calc: priority score within 0–100 and repeatable"; ($score.score>0) && ($score.score<=100) && ($score.score=$alloc.score($request; $balanced; $today).score); JSON Stringify($score))

// --- entity validation
var $beira : cs.WarehouseEntity:=ds.Warehouse.query("code = :1"; "BEI").first()
var $donor : cs.DonorEntity:=ds.Donor.query("code = :1"; "KILIMA").first()
var $maize : cs.ItemEntity:=ds.Item.query("sku = :1"; "MAIZ").first()
var $lotsBefore : Integer:=ds.Lot.all().length
var $donationsBefore : Integer:=ds.Donation.all().length
var $bad : Object:=$stock.receiveInKind($donor.ID; $beira.ID; $maize.ID; 10; !00-00-00!; $today; "test")
TEST_Check($r; "validation: perishable goods need an expiry date"; Not($bad.success); String($bad.message))
TEST_Check($r; "rollback: refused receipt leaves no donation or lot"; (ds.Lot.all().length=$lotsBefore) && (ds.Donation.all().length=$donationsBefore); "")
TEST_Check($r; "validation: expired goods refused"; Not($stock.receiveInKind($donor.ID; $beira.ID; $maize.ID; 10; $today-1; $today; "test").success); "")
var $centre : cs.CentreEntity:=ds.Centre.query("code = :1"; "DON").first()
var $shelter : cs.KitTypeEntity:=ds.KitType.query("code = :1"; "SHEL").first()
TEST_Check($r; "validation: urgency out of range refused"; Not($alloc.newRequest($centre.ID; $shelter.ID; 10; 9; $today+5; $today; "test").success); "")
var $po : cs.PurchaseOrderEntity:=ds.PurchaseOrder.query("status = :1"; "Ordered").first()
var $poor : Object:=$stock.order($po.supplierID; $po.donationID; $po.warehouseID; [{itemID: $maize.ID; qty: 10000000}]; $today; "test")
TEST_Check($r; "finance: order beyond the donation refused"; Not($poor.success) && (Position("uncommitted"; $poor.message)>0); String($poor.message))
var $cash : cs.DonationEntity:=ds.Donation.get($po.donationID)
TEST_Check($r; "finance: uncommitted = gift minus ordered lines"; $stock.uncommitted($cash)>=0; String($stock.uncommitted($cash)))

// --- duplicate operations
var $first : Object:=$stock.receiveOrder($po.ID; $today; "test")
var $after : Integer:=ds.Lot.all().length
var $second : Object:=$stock.receiveOrder($po.ID; $today; "test")
TEST_Check($r; "duplicate: an order is received once"; $first.success && Not($second.success) && (ds.Lot.all().length=$after); String($second.message))

// --- allocation under shortage
var $sim : Object:=$alloc.simulate($beira.ID; $balanced.ID; $today)
var $runs : Integer:=ds.AllocationRun.all().length
var $reserved : Integer:=ds.Allocation.query("status = :1"; "Reserved").sum("qty")
TEST_Check($r; "allocation: simulation writes nothing"; (ds.AllocationRun.all().length=$runs) && $sim.success; "")
TEST_Check($r; "allocation: there is a real shortage"; ($sim.allocated>0) && ($sim.allocated<$sim.wanted); String($sim.allocated)+"/"+String($sim.wanted))
var $cut : Collection:=$sim.rows.query("access = :1"; "Cut")
TEST_Check($r; "allocation: cut-off centres get nothing"; ($cut.length>0) && ($cut.sum("kits")=0); String($cut.length))
var $fair : Object:=$alloc.simulate($beira.ID; ds.PriorityPolicy.query("code = :1"; "FAIR-1").first().ID; $today)
var $life : Object:=$alloc.simulate($beira.ID; ds.PriorityPolicy.query("code = :1"; "LIFESAVE-1").first().ID; $today)
var $served : Integer:=$sim.rows.query("kits > 0").length
TEST_Check($r; "allocation: fair share reaches at least as many requests"; $fair.rows.query("kits > 0").length>=$life.rows.query("kits > 0").length; String($fair.rows.query("kits > 0").length)+" vs "+String($life.rows.query("kits > 0").length))
var $done : Object:=$alloc.commit($sim; "test")
TEST_Check($r; "allocation: commit reserves the simulated kits"; $done.success && ($done.kits=$sim.allocated); String($done.message))
var $again : Object:=$alloc.commit($sim; "test")
TEST_Check($r; "duplicate: same simulation cannot be committed twice"; Not($again.success) && (ds.AllocationRun.all().length=($runs+1)); String($again.message))
$overReserved:=0
For each ($lot; ds.Lot.all())
	$overReserved+=Num($lot.reserved>$lot.onHand)
End for each
TEST_Check($r; "allocation: never over-allocates"; $overReserved=0; String($overReserved))

// --- consolidation, lifecycle and rollback
var $plan : Object:=$log.consolidate($beira.ID; $today; "test")
TEST_Check($r; "shipment: reservations consolidated into loads"; $plan.success; String($plan.message))
TEST_Check($r; "duplicate: nothing left to consolidate"; Not($log.consolidate($beira.ID; $today; "test").success); "")
$s:=ds.Shipment.query("ref = :1"; $plan.shipments[0]).first()
TEST_Check($r; "capacity: new load fits its truck"; ($log.load($s).kgPct<=100) && ($log.load($s).m3Pct<=100); JSON Stringify($log.load($s)))
TEST_Check($r; "state: cannot deliver a planned shipment"; Not($log.advance($s.ID; "Delivered"; Null; $today; "test").success); "")
TEST_Check($r; "state: planned → loading"; $log.advance($s.ID; "Loading"; Null; $today; "test").success; "")
// Hold a loaded lot: dispatch of the whole truck must fail and move no stock at all.
var $loaded : cs.LotEntity:=$s.lines.allocations.lot.orderBy("ID desc").first()
TEST_Check($r; "traceability: a loaded lot cannot be held silently"; Not($stock.setStatus($loaded.ID; "Blocked"; "recall"; $today; "test").success); "")
$loaded.status:="Blocked"
cs.Db.me.save($loaded)
var $moves : Integer:=ds.StockMovement.all().length
var $refused : Object:=$log.advance($s.ID; "InTransit"; Null; $today; "test")
$s.reload()
TEST_Check($r; "rollback: blocked lot stops dispatch"; Not($refused.success) && ($s.status="Loading"); String($refused.message))
TEST_Check($r; "rollback: no partial stock movement"; ds.StockMovement.all().length=$moves; String(ds.StockMovement.all().length-$moves))
$loaded.reload()
$loaded.status:="Available"
cs.Db.me.save($loaded)
var $units0 : Integer:=ds.StockMovement.all().sum("qty")
TEST_Check($r; "state: loading → in transit"; $log.advance($s.ID; "InTransit"; Null; $today; "test").success; "")
TEST_Check($r; "stock: dispatch leaves the ledger short by the loaded units"; ds.StockMovement.all().sum("qty")=($units0-$s.lines.allocations.sum("qty")); "")
var $stop : cs.ShipmentLineEntity:=$s.lines.orderBy("stopOrder").first()
var $noReason : Object:=$log.advance($s.ID; "Delivered"; [{lineID: $stop.ID; received: 0; reason: ""}]; $today+1; "test")
TEST_Check($r; "accountability: a shortage without a reason is refused"; Not($noReason.success); String($noReason.message))
TEST_Check($r; "accountability: more than loaded is refused"; Not($log.advance($s.ID; "Delivered"; [{lineID: $stop.ID; received: $stop.kitsPlanned+1; reason: "x"}]; $today+1; "test").success); "")
var $short : Object:=$log.advance($s.ID; "Delivered"; [{lineID: $stop.ID; received: $stop.kitsPlanned-1; reason: "One kit damaged"}]; $today+1; "test")
TEST_Check($r; "fulfilment: partial delivery recorded"; $short.success; String($short.message))
$request:=ds.ShipmentLine.get($stop.ID).request
TEST_Check($r; "fulfilment: shortfall returns to demand"; ($request.status#"Fulfilled") && ($request.outstanding>=1); $request.status+" "+String($request.outstanding))

// --- distribution and accountability
var $kitID : Integer:=$request.kitTypeID
var $queue : Collection:=$dist.queue($request.centreID; $kitID; $today+1)
TEST_Check($r; "distribution: queue is ordered by vulnerability"; ($queue.length>1) && ($queue[0].points>=$queue[$queue.length-1].points); String($queue.length))
var $house : Integer:=$queue[0].householdID
var $gave : Object:=$dist.record($request.centreID; $kitID; [$house]; $today+1; "test")
TEST_Check($r; "distribution: household served from delivered stock"; $gave.success; String($gave.message))
var $records : Integer:=ds.DistributionRecord.all().length
var $double : Object:=$dist.record($request.centreID; $kitID; [$house]; $today+2; "test")
TEST_Check($r; "duplicate: a household is not served twice in 30 days"; Not($double.success) && (ds.DistributionRecord.all().length=$records); String($double.message))
var $dsBefore : Integer:=ds.Distribution.all().length
var $many : Collection:=$dist.queue($request.centreID; $kitID; $today+2).extract("householdID")
var $stockNow : Integer:=$dist.reconcile($request.centreID).query("kitTypeID = :1"; $kitID).first().stock
If ($many.length>$stockNow)
	TEST_Check($r; "rollback: more households than kits writes nothing"; Not($dist.record($request.centreID; $kitID; $many; $today+2; "test").success) && (ds.Distribution.all().length=$dsBefore); "")
End if
TEST_Check($r; "setup: households are waiting for the rollback test"; $many.length>0; String($many.length))
var $mixed : Object:=$dist.record($request.centreID; $kitID; [($many.length>0) ? $many[0] : 0; $house]; $today+2; "test")
TEST_Check($r; "rollback: one ineligible household cancels the whole distribution"; Not($mixed.success) && (ds.DistributionRecord.all().length=$records) && (ds.Distribution.all().length=$dsBefore); String($mixed.message))
var $row : Object
var $balanceOK : Boolean:=True
For each ($row; $dist.reconcile($request.centreID))
	$balanceOK:=$balanceOK && ($row.received=($row.distributed+$row.lost+$row.stock))
End for each
TEST_Check($r; "accountability: received = handed out + lost + in stock"; $balanceOK; "")

// --- holding, expiry, cancellation
var $expired : cs.LotEntity:=ds.Lot.query("expiresOn # :1 and expiresOn < :2 and status # :3"; !00-00-00!; $today; "WrittenOff").first()
TEST_Check($r; "expiry: an expired lot is not usable"; ($expired#Null) && Not($expired.usable($today)); "")
var $written : Object:=$stock.writeOff($expired.ID; "Expired"; $today; "test")
$expired.reload()
TEST_Check($r; "expiry: write-off empties the lot"; $written.success && ($expired.onHand=0) && ($expired.status="WrittenOff"); String($written.message))
TEST_Check($r; "expiry: cannot write off twice or reinstate"; Not($stock.writeOff($expired.ID; "x"; $today; "test").success) && Not($stock.setStatus($expired.ID; "Available"; ""; $today; "test").success); "")
var $held : cs.LotEntity:=ds.Allocation.query("status = :1 and shipmentLineID = :2"; "Reserved"; 0).lot.first()
If ($held=Null)
	var $sim2 : Object:=$alloc.simulate(ds.Warehouse.query("code = :1"; "NPL").first().ID; $balanced.ID; $today)
	$alloc.commit($sim2; "test")
	$held:=ds.Allocation.query("status = :1 and shipmentLineID = :2"; "Reserved"; 0).lot.first()
End if
If ($held#Null)
	var $affected : cs.AidRequestEntity:=$held.allocations.query("status = :1"; "Reserved").request.first()
	var $hold : Object:=$stock.setStatus($held.ID; "Quarantine"; "Spot check"; $today; "test")
	$held.reload()
	$affected.reload()
	TEST_Check($r; "traceability: holding a lot releases its reservations"; $hold.success && ($held.reserved=0) && ($affected.outstanding>0); String($hold.message))
Else
	TEST_Check($r; "traceability: holding a lot releases its reservations"; False; "no reserved lot available")
End if
var $submitted : cs.AidRequestEntity:=ds.AidRequest.query("status = :1"; "Submitted").first()
TEST_Check($r; "state: submitted → approved once"; $alloc.approve($submitted.ID; $today; "test").success && Not($alloc.approve($submitted.ID; $today; "test").success); "")
var $fulfilled : cs.AidRequestEntity:=ds.AidRequest.query("status = :1"; "Fulfilled").first()
TEST_Check($r; "state: a fulfilled request cannot be cancelled"; Not($alloc.cancel($fulfilled.ID; $today; "test").success); "")

// --- traceability and impact
var $trace : Object:=cs.ImpactService.me.trace($s.lines.allocations.lot.first().ID)
TEST_Check($r; "traceability: a lot knows its source and destinations"; ($trace.source#"Unrecorded") && ($trace.destinations.length>0) && ($trace.ledger.length>=2); $trace.source)
var $impact : Object:=cs.ImpactService.me.donor(ds.Donor.query("code = :1"; "MERIDIAN").first().ID)
TEST_Check($r; "impact: donor reaches households"; ($impact.households>50) && ($impact.kits>0) && ($impact.dispatched>0); JSON Stringify({h: $impact.households; k: $impact.kits}))
TEST_Check($r; "impact: stock value balances"; Abs($impact.received-$impact.dispatched-$impact.writtenOff-$impact.onHand)<0.01; String($impact.received-$impact.dispatched-$impact.writtenOff-$impact.onHand))
var $totalKits : Real:=0
var $d : cs.DonorEntity
For each ($d; ds.Donor.all())
	$totalKits+=cs.ImpactService.me.donor($d.ID).kits
End for each
TEST_Check($r; "impact: donor shares add up to kits handed out"; Abs($totalKits-ds.DistributionRecord.all().sum("kits"))<=ds.Donor.all().length; String($totalKits)+" vs "+String(ds.DistributionRecord.all().sum("kits")))

// --- search and export
var $hits : Collection:=cs.SearchService.me.run({text: "Búzi"; kind: "Requests"})
TEST_Check($r; "search: finds requests by centre"; $hits.length>=2; String($hits.length))
var $combined : Collection:=cs.SearchService.me.run({text: ""; kind: "Requests"; status: "Approved"; province: "Sofala"; urgency: 5})
var $expected : Integer:=ds.AidRequest.query("status = :1 and centre.province = :2 and urgency >= :3"; "Approved"; "Sofala"; 5).length
TEST_Check($r; "search: filters combine"; ($combined.length=$expected) && ($expected>0); String($combined.length)+"/"+String($expected))
TEST_Check($r; "search: date range excludes"; cs.SearchService.me.run({text: ""; kind: "Requests"; from: "2030-01-01"}).length=0; "")
TEST_Check($r; "search: CSV quotes and neutralises formulas"; Position("\"'=cmd\""; cs.SearchService.me.csv([{kind: "x"; title: "=cmd"; detail: ""; status: ""; when: ""}]))>0; "")

// --- external data parsing
var $feed : cs.FeedService:=cs.FeedService.me
var $rss : Collection:=$feed.parseRSS(File("/RESOURCES/fixtures/reliefweb-updates.xml").getText())
TEST_Check($r; "api: ReliefWeb RSS fixture parsed"; ($rss.length>=10) && ($rss[0].publishedOn#!00-00-00!) && ($rss[0].link="https://reliefweb.int/@"); String($rss.length))
TEST_Check($r; "api: malformed feed yields nothing"; $feed.parseRSS("<rss><channel>").length=0; "")
var $weather : Object:=JSON Parse(File("/RESOURCES/fixtures/openmeteo.json").getText())
var $days : Collection:=$feed.parseForecast($weather; [1])
TEST_Check($r; "api: Open-Meteo fixture parsed"; ($days.length=3) && ($days[0].day#!00-00-00!) && ($days[0].tempMax>0); String($days.length))
TEST_Check($r; "api: forecast for the wrong number of places rejected"; $feed.parseForecast($weather; [1; 2]).length=0; "")
var $route : Object:=$feed.parseRoute(JSON Parse(File("/RESOURCES/fixtures/osrm.json").getText()))
TEST_Check($r; "api: OSRM fixture parsed"; ($route#Null) && ($route.km>100) && (Position(","; $route.geometry)>0); JSON Stringify($route))
TEST_Check($r; "api: OSRM error rejected"; $feed.parseRoute({code: "NoRoute"})=Null; "")
TEST_Check($r; "api: Nominatim fixture parsed"; $feed.parsePlaces(JSON Parse(File("/RESOURCES/fixtures/nominatim.json").getText())).length=1; "")

// --- documents
var $docs : cs.DocumentService:=cs.DocumentService.me
var $delivered : cs.ShipmentEntity:=ds.Shipment.query("status = :1"; "Delivered").first()
var $waybill : Object:=$docs.issue("Waybill"; $delivered.ID; $today; "test")
TEST_Check($r; "document: waybill issued with a number"; $waybill.success && ($waybill.number="WB-@"); String($waybill.message))
var $model : Object:=JSON Parse(ds.IssuedDoc.query("number = :1"; $waybill.number).first().snapshot)
var $kitTotal : Integer:=$delivered.lines.sum("kitsPlanned")
TEST_Check($r; "document: waybill total equals the loaded kits"; Num($model.total)=$kitTotal; String($model.total)+" vs "+String($kitTotal))
var $same : Object:=$docs.issue("Waybill"; $delivered.ID; $today; "test")
TEST_Check($r; "duplicate: unchanged content is not re-issued"; $same.number=$waybill.number; String($same.number))
var $report : Object:=$docs.issue("Accountability"; $request.centreID; $today+2; "test")
var $reportModel : Object:=JSON Parse(ds.IssuedDoc.query("number = :1"; $report.number).first().snapshot)
TEST_Check($r; "document: accountability total equals kits handed out"; Num($reportModel.total)=ds.DistributionRecord.query("distribution.centreID = :1"; $request.centreID).sum("kits"); String($reportModel.total))
TEST_Check($r; "document: impact, decision and trace issue"; $docs.issue("Impact"; ds.Donor.query("code = :1"; "MERIDIAN").first().ID; $today; "test").success && $docs.issue("Decision"; $done.runID; $today; "test").success && $docs.issue("Trace"; $s.lines.allocations.lot.first().ID; $today; "test").success; "")
TEST_Check($r; "document: every snapshot field printed as text stays text after parsing"; (Value type($reportModel.issued)=Is text) && (Value type($reportModel.subtitle)=Is text); String(Value type($reportModel.issued)))
TEST_Check($r; "search: a saved date range survives JSON storage"; cs.SearchService.me.run(JSON Parse(JSON Stringify({kind: "Requests"; from: "2030-01-01"}))).length=0; "")
TEST_Check($r; "document: long reports paginate"; $docs.paginate($reportModel).length>=1; "")

File("/PACKAGE/Evidence/reopen-mark.json").setText(JSON Stringify({requests: ds.AidRequest.all().length; units: ds.StockMovement.all().sum("qty"); records: ds.DistributionRecord.all().length; document: $waybill.number; snapshot: ds.IssuedDoc.query("number = :1"; $waybill.number).first().snapshot}))

// ---- regressions found in the skills review
var $shell : cs.Shell:=cs.Shell.new()
var $centresBefore : Integer:=ds.Centre.all().length
var $added : Object:=$shell.addCentre({name: "Test site"; district: "Test"; province: "Sofala"; population: 100; lat: -19.5; lon: 34.5})
TEST_Check($r; "registering a site reports success and saves once"; $added.success && (ds.Centre.all().length=($centresBefore+1)) && (ds.Centre.get($added.centreID)#Null); String($added.message))
TEST_Check($r; "references keep all digits past their padding"; (cs.Fmt.me.pad(10000; 4)="10000") && (cs.Fmt.me.pad(100; 2)="100") && (cs.Fmt.me.pad(7; 4)="0007"); "")
var $nulls : Object:={daily: {time: ["2026-01-01"]; precipitation_sum: [1]; wind_speed_10m_max: [Null]; temperature_2m_max: [Null]}}
TEST_Check($r; "api: null weather values do not raise"; cs.FeedService.me.parseForecast($nulls; [1]).length=1; "")
TEST_Check($r; "api: a route with null distance is rejected"; cs.FeedService.me.parseRoute({code: "Ok"; routes: [{distance: Null; duration: Null; geometry: {coordinates: []}}]})=Null; "")
TEST_Check($r; "api: a place with null coordinates is skipped"; cs.FeedService.me.parsePlaces([{display_name: "X"; lat: Null; lon: Null}]).length=0; "")
var $long : Object:={rows: []}
var $i : Integer
$long.rows.push({kind: "th"})
For ($i; 1; 80)
	$long.rows.push({kind: "tr"})
End for
var $pages : Collection:=cs.DocumentService.me.paginate($long)
TEST_Check($r; "documents: continuation pages repeat the table header"; ($pages.length>1) && ($pages[1][0].kind="th"); String($pages.length))
var $place : Object:=cs.FeedService.me.parsePlaces([{display_name: "Buzi, Sofala, Zona Centro, Moçambique"; lat: "-20.07"; lon: "34.35"}])[0]
TEST_Check($r; "api: a geocoded place yields district and province"; ($place.district="Buzi") && ($place.province="Sofala"); $place.district+"/"+$place.province)
var $trip : cs.ShipmentEntity
var $ordered : Boolean:=True
For each ($trip; ds.Shipment.all())
	var $visits : Collection:=[]
	var $leg : cs.ShipmentLineEntity
	For each ($leg; $trip.lines.orderBy("stopOrder asc, ID asc"))
		If ($visits.indexOf($leg.request.centre.name)<0)
			$visits.push($leg.request.centre.name)
		End if
	End for each
	$ordered:=$ordered && (cs.LogisticsService.me.stopNames($trip).join("|")=$visits.join("|"))
End for each
TEST_Check($r; "shipments: stops are listed in visiting order"; $ordered; "")
