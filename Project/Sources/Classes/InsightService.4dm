// Operational questions, answered from records.
singleton Class constructor()

Function tiles($day : Date) : Object
	var $wanted; $outstanding : Integer
	var $r : cs.AidRequestEntity
	For each ($r; ds.AidRequest.query("status # :1 and status # :2"; "Cancelled"; "Submitted"))
		$wanted+=$r.kits
		$outstanding+=$r.kits-$r.received
	End for each
	var $expiring : Integer:=0
	var $lot : cs.LotEntity
	For each ($lot; ds.Lot.query("expiresOn # :1 and expiresOn <= :2 and status # :3"; !00-00-00!; $day+60; "WrittenOff"))
		$expiring+=Num($lot.onHand>0)
	End for each
	return {outstanding: $outstanding; coverage: cs.Fmt.me.pct($wanted-$outstanding; $wanted); inTransit: ds.Shipment.query("status = :1"; "InTransit").length; expiring: $expiring; households: ds.DistributionRecord.all().household.length}

Function pipeline($day : Date) : Collection
	var $lines : cs.ShipmentLineSelection:=ds.ShipmentLine.query("shipment.status = :1"; "Delivered")
	return [\
		{label: "Donated"; value: cs.Fmt.me.usd(ds.Donation.all().sum("amountUSD")); page: 6}; \
		{label: "Units in stock"; value: cs.Fmt.me.int(ds.StockMovement.all().sum("qty")); page: 2}; \
		{label: "Kits reserved"; value: cs.Fmt.me.int(This.reservedKits()); page: 3}; \
		{label: "Kits on road"; value: cs.Fmt.me.int(ds.ShipmentLine.query("shipment.status = :1"; "InTransit").sum("kitsPlanned")); page: 4}; \
		{label: "At centres"; value: cs.Fmt.me.int($lines.sum("kitsReceived")-ds.DistributionRecord.all().sum("kits")-ds.CentreLoss.all().sum("kits")); page: 5}; \
		{label: "Kits handed out"; value: cs.Fmt.me.int(ds.DistributionRecord.all().sum("kits")); page: 5}]

Function reservedKits() : Integer
	var $n : Integer:=0
	var $r : cs.AidRequestEntity
	For each ($r; ds.Allocation.query("status = :1 and shipmentLineID = :2"; "Reserved"; 0).request)
		$n+=$r.reservedKits
	End for each
	return $n

// Each exception names the page and record where it can be acted on.
Function exceptions($day : Date) : Collection
	var $out : Collection:=[]
	var $r : cs.AidRequestEntity
	For each ($r; ds.AidRequest.query("status # :1 and status # :2 and neededBy < :3"; "Fulfilled"; "Cancelled"; $day).orderBy("neededBy"))
		$out.push({rank: 1; severity: "Overdue"; title: $r.ref+" · "+$r.centre.name; detail: String($r.kits-$r.received)+" "+$r.kitType.name+" still missing, due "+cs.Fmt.me.date($r.neededBy); page: 3; id: $r.ID})
	End for each
	var $c : cs.CentreEntity
	For each ($c; ds.Centre.query("access # :1"; "Open"))
		$out.push({rank: ($c.access="Cut") ? 0 : 2; severity: "Access "+Lowercase($c.access); title: $c.name; detail: $c.accessNote; page: 5; id: $c.ID})
	End for each
	var $lot : cs.LotEntity
	For each ($lot; ds.Lot.query("status # :1"; "WrittenOff").orderBy("expiresOn"))
		If ($lot.onHand<=0)
			continue
		End if
		Case of
			: ($lot.daysLeft($day)<=0)
				$out.push({rank: 1; severity: "Expired"; title: $lot.lotNo+" · "+$lot.item.name; detail: String($lot.onHand)+" units in "+$lot.warehouse.name+" expired "+cs.Fmt.me.date($lot.expiresOn); page: 2; id: $lot.ID})
			: ($lot.status#"Available")
				$out.push({rank: 3; severity: $lot.status; title: $lot.lotNo+" · "+$lot.item.name; detail: $lot.note; page: 2; id: $lot.ID})
			: ($lot.daysLeft($day)<=45) && ($lot.free>0)
				$out.push({rank: 4; severity: "Expiring"; title: $lot.lotNo+" · "+$lot.item.name; detail: String($lot.free)+" free units, "+String($lot.daysLeft($day))+" days left — allocate first"; page: 2; id: $lot.ID})
		End case
	End for each
	var $s : cs.ShipmentEntity
	For each ($s; ds.Shipment.query("status = :1 or status = :2 or status = :3"; "Planned"; "Loading"; "InTransit"))
		If ($s.status="InTransit") && ($s.etaOn<$day)
			$out.push({rank: 1; severity: "Late"; title: $s.ref+" · "+$s.truck.plate; detail: "Expected "+cs.Fmt.me.date($s.etaOn)+", not yet confirmed"; page: 4; id: $s.ID})
		End if
		var $risk : Text:=cs.LogisticsService.me.risk($s; $day)
		If ($risk#"")
			$out.push({rank: 2; severity: "Route risk"; title: $s.ref+" · "+$s.status; detail: $risk; page: 4; id: $s.ID})
		End if
	End for each
	var $line : cs.ShipmentLineEntity
	For each ($line; ds.ShipmentLine.query("shortReason # :1"; "").orderBy("ID desc"))
		$out.push({rank: 5; severity: "Short delivery"; title: $line.shipment.ref+" · "+$line.request.centre.name; detail: String($line.kitsPlanned-$line.kitsReceived)+" kits: "+$line.shortReason; page: 4; id: $line.shipmentID})
	End for each
	return $out.orderBy("rank asc, title asc")

// Open demand per item compared with free stock, across all warehouses.
Function shortages($warehouseID : Integer; $day : Date) : Collection
	var $need : Object:={}
	var $r : cs.AidRequestEntity
	For each ($r; ds.AidRequest.query("status # :1 and status # :2 and status # :3"; "Fulfilled"; "Cancelled"; "Submitted"))
		var $left : Integer:=$r.outstanding
		If ($left>0) && (($warehouseID=0) || (cs.LogisticsService.me.nearestWarehouse($r.centre).ID=$warehouseID))
			var $kl : cs.KitLineEntity
			For each ($kl; $r.kitType.lines)
				$need[String($kl.itemID)]:=Num($need[String($kl.itemID)])+($kl.qty*$left)
			End for each
		End if
	End for each
	var $out : Collection:=[]
	var $row : Object
	For each ($row; cs.StockService.me.position($warehouseID; $day))
		var $demand : Integer:=Num($need[String($row.itemID)])
		If ($demand>0)
			$out.push({itemID: $row.itemID; item: $row.item; unit: $row.unit; demand: $demand; free: $row.free; gap: ($demand>$row.free) ? ($demand-$row.free) : 0})
		End if
	End for each
	return $out.orderBy("gap desc, demand desc")
