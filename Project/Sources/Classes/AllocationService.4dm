// Allocation under shortage. simulate() never writes; commit() re-runs inside a transaction
// and refuses when stock or demand moved since the simulation the operator looked at.
singleton Class constructor()

// Explainable priority score, 0–100.
Function score($request : cs.AidRequestEntity; $policy : cs.PriorityPolicyEntity; $day : Date) : Object
	var $households : cs.HouseholdSelection:=$request.centre.households.query("active = :1"; True)
	var $vulnerable : Integer:=$households.query("under5 > 0 or elderly > 0 or pregnant = :1 or disabled = :1"; True).length
	var $u : Real:=$request.urgency/5
	var $v : Real:=($households.length=0) ? 0 : ($vulnerable/$households.length)
	var $waited : Integer:=$day-$request.requestedOn
	var $w : Real:=(($waited>30) ? 30 : (($waited<0) ? 0 : $waited))/30
	var $left : Integer:=$request.neededBy-$day
	var $d : Real:=1-((($left>14) ? 14 : (($left<0) ? 0 : $left))/14)
	var $sum : Real:=$policy.wUrgency+$policy.wVulnerability+$policy.wWaiting+$policy.wDeadline
	var $score : Real:=100*(($u*$policy.wUrgency)+($v*$policy.wVulnerability)+($w*$policy.wWaiting)+($d*$policy.wDeadline))/$sum
	return {score: Round($score; 1); urgency: $request.urgency; vulnerable: Round($v*100; 0); waited: $waited; daysLeft: $left}

// Changes whenever anything an allocation depends on changes.
Function stamp() : Text
	return String(ds.StockMovement.all().length)+"."+String(ds.StockMovement.all().sum("qty"))+"."+String(ds.Allocation.query("status = :1"; "Reserved").sum("qty"))+"."+String(ds.Lot.query("status = :1"; "Available").length)+"."+String(ds.AidRequest.query("status # :1"; "Cancelled").sum("kits"))+"."+String(ds.ShipmentLine.all().sum("kitsReceived"))

// Free usable stock of one warehouse: itemID → lots in first-expired-first-out order.
Function _pool($warehouseID : Integer; $day : Date) : Object
	var $pool : Object:={}
	var $lot : cs.LotEntity
	For each ($lot; ds.Lot.query("warehouseID = :1 and status = :2"; $warehouseID; "Available"))
		If ($lot.usable($day))
			var $free : Integer:=$lot.free
			If ($free>0)
				var $key : Text:=String($lot.itemID)
				$pool[$key]:=$pool[$key] || []
				$pool[$key].push({lotID: $lot.ID; lotNo: $lot.lotNo; free: $free; expiry: $lot.daysLeft($day); item: $lot.item.name})
			End if
		End if
	End for each
	For each ($key; $pool)
		$pool[$key]:=$pool[$key].orderBy("expiry asc, lotID asc")
	End for each
	return $pool

Function _possible($pool : Object; $lines : Collection) : Object
	var $best : Integer:=1000000
	var $limit : Text:=""
	var $line : Object
	For each ($line; $lines)
		var $lots : Collection:=$pool[String($line.itemID)] || []
		var $n : Integer:=Num($lots.sum("free"))\$line.qty
		If ($n<$best)
			$best:=$n
			$limit:=$line.name
		End if
	End for each
	return {kits: $best; limit: $limit}

// Takes whole kits only: every component or none.
Function _take($pool : Object; $lines : Collection; $kits : Integer; $taken : Object)
	var $line : Object
	For each ($line; $lines)
		var $need : Integer:=$line.qty*$kits
		var $lot : Object
		For each ($lot; $pool[String($line.itemID)])
			If ($need=0)
				break
			End if
			var $n : Integer:=($lot.free<$need) ? $lot.free : $need
			If ($n>0)
				$lot.free-=$n
				$need-=$n
				var $key : Text:=String($lot.lotID)
				$taken[$key]:=$taken[$key] || {lotID: $lot.lotID; lotNo: $lot.lotNo; item: $lot.item; qty: 0}
				$taken[$key].qty+=$n
			End if
		End for each
	End for each

Function simulate($warehouseID : Integer; $policyID : Integer; $day : Date) : Object
	var $policy : cs.PriorityPolicyEntity:=ds.PriorityPolicy.get($policyID)
	var $warehouse : cs.WarehouseEntity:=ds.Warehouse.get($warehouseID)
	If ($policy=Null) || ($warehouse=Null)
		return {success: False; message: "Choose a warehouse and a priority policy."}
	End if
	var $rows : Collection:=[]
	var $r : cs.AidRequestEntity
	For each ($r; ds.AidRequest.query("status # :1 and status # :2 and status # :3"; "Submitted"; "Cancelled"; "Fulfilled"))
		var $outstanding : Integer:=$r.outstanding
		If ($outstanding>0) && (cs.LogisticsService.me.nearestWarehouse($r.centre).ID=$warehouseID)
			var $s : Object:=This.score($r; $policy; $day)
			var $lines : Collection:=[]
			var $kl : cs.KitLineEntity
			For each ($kl; $r.kitType.lines)
				$lines.push({itemID: $kl.itemID; qty: $kl.qty; name: $kl.item.name})
			End for each
			$rows.push({requestID: $r.ID; ref: $r.ref; centre: $r.centre.name; kit: $r.kitType.name; access: $r.centre.access; wanted: $outstanding; kits: 0; score: $s.score; why: "urgency "+String($s.urgency)+"/5 · "+String($s.vulnerable)+" % vulnerable · waiting "+String($s.waited)+" d · "+String($s.daysLeft)+" d left"; limit: ""; lines: $lines; taken: {}})
		End if
	End for each
	$rows:=$rows.orderBy("score desc, ref asc")
	var $pool : Object:=This._pool($warehouseID; $day)
	var $row : Object
	var $can : Object
	If ($policy.fairShare)
		// Water-filling: the next kit goes to whoever has the lowest coverage relative to their score.
		var $open : Collection:=$rows.query("access # :1"; "Cut")
		While ($open.length>0)
			var $pick : Object:=Null
			var $low : Real:=1000000000
			For each ($row; $open)
				var $need : Real:=($row.kits/$row.wanted)/($row.score+1)
				If ($need<$low)
					$low:=$need
					$pick:=$row
				End if
			End for each
			$can:=This._possible($pool; $pick.lines)
			var $step : Integer:=$pick.wanted\20
			$step:=($step<1) ? 1 : $step
			$step:=($step>($pick.wanted-$pick.kits)) ? ($pick.wanted-$pick.kits) : $step
			$step:=($step>$can.kits) ? $can.kits : $step
			If ($step>0)
				This._take($pool; $pick.lines; $step; $pick.taken)
				$pick.kits+=$step
			End if
			If ($step=0) || ($pick.kits>=$pick.wanted)
				$pick.limit:=($pick.kits>=$pick.wanted) ? "" : $can.limit
				$open.remove($open.indexOf($pick))
			End if
		End while
	Else
		For each ($row; $rows)
			If ($row.access#"Cut")
				$can:=This._possible($pool; $row.lines)
				var $give : Integer:=($can.kits<$row.wanted) ? $can.kits : $row.wanted
				If ($give>0)
					This._take($pool; $row.lines; $give; $row.taken)
					$row.kits:=$give
				End if
				$row.limit:=($give<$row.wanted) ? $can.limit : ""
			End if
		End for each
	End if
	For each ($row; $rows)
		$row.short:=$row.wanted-$row.kits
		$row.reason:=($row.access="Cut") ? "Road access cut" : (($row.short=0) ? "Fully covered" : ("Short of "+$row.limit))
	End for each
	return {success: True; rows: $rows; policyID: $policyID; warehouseID: $warehouseID; policy: $policy.name+" v"+String($policy.version); warehouse: $warehouse.name; wanted: Num($rows.sum("wanted")); allocated: Num($rows.sum("kits")); stamp: This.stamp(); day: $day}

Function commit($sim : Object; $actor : Text) : Object
	var $me : cs.AllocationService:=This
	return cs.Db.me.atomic(Formula($me._commit($sim; $actor)))

Function _commit($sim : Object; $actor : Text) : Object
	If ($sim=Null) || (Not(Bool($sim.success)))
		cs.Db.me.refuse("Run a simulation first.")
	End if
	If (This.stamp()#$sim.stamp)
		cs.Db.me.refuse("Stock or demand changed since this simulation. Run it again before committing.")
	End if
	var $fresh : Object:=This.simulate($sim.warehouseID; $sim.policyID; $sim.day)
	If ($fresh.allocated=0)
		cs.Db.me.refuse("Nothing can be allocated from this warehouse.")
	End if
	var $decision : Object:={policy: $fresh.policy; warehouse: $fresh.warehouse; rows: []}
	var $row : Object
	For each ($row; $fresh.rows)
		$decision.rows.push({ref: $row.ref; centre: $row.centre; kit: $row.kit; wanted: $row.wanted; kits: $row.kits; score: $row.score; why: $row.why; reason: $row.reason})
	End for each
	var $run : cs.AllocationRunEntity:=cs.Db.me.make(ds.AllocationRun; {ref: cs.Db.me.nextRef("AL"); policyID: $sim.policyID; warehouseID: $sim.warehouseID; runOn: $sim.day; actor: $actor; kitsRequested: $fresh.wanted; kitsAllocated: $fresh.allocated; stockStamp: $sim.stamp; decision: JSON Stringify($decision)})
	For each ($row; $fresh.rows)
		If ($row.kits>0)
			var $key : Text
			For each ($key; $row.taken)
				cs.Db.me.make(ds.Allocation; {requestID: $row.requestID; lotID: $row.taken[$key].lotID; runID: $run.ID; qty: $row.taken[$key].qty; status: "Reserved"})
			End for each
			This.refreshStatus(ds.AidRequest.get($row.requestID))
		End if
	End for each
	cs.Db.me.log($sim.day; "Allocation"; $run.ref; "Committed"; $actor; String($fresh.allocated)+" of "+String($fresh.wanted)+" kits from "+$fresh.warehouse+" under "+$fresh.policy)
	return {runID: $run.ID; ref: $run.ref; kits: $fresh.allocated}

// Status follows the quantities; it is recalculated after every event that moves them.
Function refreshStatus($request : cs.AidRequestEntity)
	$request.reload()
	If ($request.status="Cancelled") || ($request.status="Submitted")
		return
	End if
	var $received : Integer:=$request.received
	var $covered : Integer:=$received+$request.inTransit+$request.reservedKits
	Case of
		: ($received>=$request.kits)
			$request.status:="Fulfilled"
		: ($covered>=$request.kits)
			$request.status:="Allocated"
		: ($covered>0)
			$request.status:="PartiallyAllocated"
		Else
			$request.status:="Approved"
	End case
	cs.Db.me.save($request)

// Releases every not-yet-dispatched reservation touching a lot. Whole kits are released,
// so the other components of those kits return to stock too. Call inside a transaction.
Function releaseLot($lot : cs.LotEntity; $day : Date; $actor : Text) : Integer
	var $hit : cs.AllocationSelection:=$lot.allocations.query("status = :1"; "Reserved")
	If ($hit.length=0)
		return 0
	End if
	var $freed : Integer:=$hit.sum("qty")
	var $a : cs.AllocationEntity
	For each ($a; $hit)
		If ($a.shipmentLineID>0)
			cs.Db.me.refuse("Lot "+$lot.lotNo+" is loaded on shipment "+$a.shipmentLine.shipment.ref+". Cancel that shipment first.")
		End if
	End for each
	var $request : cs.AidRequestEntity
	For each ($request; $hit.request)
		This._release($request)
		cs.Db.me.log($day; "Request"; $request.ref; "Released"; $actor; "Reservation released because lot "+$lot.lotNo+" was held.")
	End for each
	return $freed

Function _release($request : cs.AidRequestEntity)
	var $a : cs.AllocationEntity
	For each ($a; $request.allocations.query("status = :1 and shipmentLineID = :2"; "Reserved"; 0))
		$a.status:="Released"
		cs.Db.me.save($a)
	End for each
	This.refreshStatus($request)

Function approve($requestID : Integer; $day : Date; $actor : Text) : Object
	var $me : cs.AllocationService:=This
	return cs.Db.me.atomic(Formula($me._transition($requestID; "Approved"; $day; $actor)))

Function cancel($requestID : Integer; $day : Date; $actor : Text) : Object
	var $me : cs.AllocationService:=This
	return cs.Db.me.atomic(Formula($me._transition($requestID; "Cancelled"; $day; $actor)))

Function _transition($requestID : Integer; $to : Text; $day : Date; $actor : Text) : Object
	var $request : cs.AidRequestEntity:=ds.AidRequest.get($requestID)
	If ($request=Null)
		cs.Db.me.refuse("Choose a request.")
	End if
	$request.reload()
	Case of
		: ($to="Approved") && ($request.status#"Submitted")
			cs.Db.me.refuse($request.ref+" is "+$request.status+"; only a submitted request can be approved.")
		: ($to="Cancelled") && ((["Fulfilled"; "Cancelled"].indexOf($request.status)>=0) || ($request.inTransit>0))
			cs.Db.me.refuse($request.ref+" can no longer be cancelled: it is "+$request.status+" or has kits on the road.")
	End case
	If ($to="Cancelled")
		This._release($request)
		$request.reload()
	End if
	$request.status:=$to
	cs.Db.me.save($request)
	cs.Db.me.log($day; "Request"; $request.ref; $to; $actor; "")
	return {}

Function newRequest($centreID : Integer; $kitTypeID : Integer; $kits : Integer; $urgency : Integer; $neededBy : Date; $day : Date; $actor : Text) : Object
	var $me : cs.AllocationService:=This
	return cs.Db.me.atomic(Formula($me._newRequest($centreID; $kitTypeID; $kits; $urgency; $neededBy; $day; $actor)))

Function _newRequest($centreID : Integer; $kitTypeID : Integer; $kits : Integer; $urgency : Integer; $neededBy : Date; $day : Date; $actor : Text) : Object
	If (ds.Centre.get($centreID)=Null) || (ds.KitType.get($kitTypeID)=Null)
		cs.Db.me.refuse("Choose a centre and a relief package.")
	End if
	If ($kits<1) || ($kits>5000) || ($urgency<1) || ($urgency>5) || ($neededBy<$day)
		cs.Db.me.refuse("Kits must be 1–5000, urgency 1–5 and the needed-by date not in the past.")
	End if
	If (ds.AidRequest.query("centreID = :1 and kitTypeID = :2 and (status = :3 or status = :4)"; $centreID; $kitTypeID; "Submitted"; "Approved").length>0)
		cs.Db.me.refuse("An open request for this package at this centre already exists.")
	End if
	var $r : cs.AidRequestEntity:=cs.Db.me.make(ds.AidRequest; {ref: cs.Db.me.nextRef("RQ"); centreID: $centreID; kitTypeID: $kitTypeID; kits: $kits; urgency: $urgency; requestedOn: $day; neededBy: $neededBy; status: "Submitted"})
	cs.Db.me.log($day; "Request"; $r.ref; "Submitted"; $actor; String($kits)+" × "+$r.kitType.name+" for "+$r.centre.name)
	return {requestID: $r.ID; ref: $r.ref}
