// Traces each donation forward: lots → dispatched kits → households, and backward from a lot.
singleton Class constructor()

// Share of a shipment line's goods (by value) that came from one donor.
Function _share($line : cs.ShipmentLineEntity; $donorID : Integer) : Real
	var $all; $mine : Real
	var $a : cs.AllocationEntity
	For each ($a; $line.allocations)
		var $value : Real:=$a.qty*$a.lot.unitCost
		$all+=$value
		If ($a.lot.donation.donorID=$donorID)
			$mine+=$value
		End if
	End for each
	return ($all=0) ? 0 : ($mine/$all)

Function donor($donorID : Integer) : Object
	var $donor : cs.DonorEntity:=ds.Donor.get($donorID)
	var $cash : cs.DonationSelection:=$donor.donations.query("kind = :1"; "Cash")
	var $out : Object:={donorID: $donorID; donor: $donor.name; donorType: $donor.donorType; given: $donor.donations.sum("amountUSD"); cash: $cash.sum("amountUSD"); inKind: $donor.donations.query("kind = :1"; "InKind").sum("amountUSD"); committed: 0; received: 0; onHand: 0; dispatched: 0; writtenOff: 0; kits: 0; households: 0; people: 0; centres: []; sectors: []}
	var $pl : cs.PurchaseLineEntity
	For each ($pl; $cash.orders.query("status # :1"; "Cancelled").lines)
		$out.committed+=$pl.qty*$pl.unitCost
	End for each
	var $lots : cs.LotSelection:=$donor.donations.lots
	var $m : cs.StockMovementEntity
	For each ($m; $lots.movements)
		var $value : Real:=$m.qty*$m.lot.unitCost
		$out.onHand+=$value
		Case of
			: ($m.kind="Receipt")
				$out.received+=$value
			: ($m.kind="Dispatch")
				$out.dispatched-=$value
			: ($m.kind="WriteOff")
				$out.writtenOff-=$value
		End case
	End for each
	var $lines : cs.ShipmentLineSelection:=$lots.allocations.query("status = :1"; "Dispatched").shipmentLine
	var $households : Object:={}
	var $sectors : Object:={}
	var $centres : Object:={}
	var $line : cs.ShipmentLineEntity
	For each ($line; $lines)
		var $share : Real:=This._share($line; $donorID)
		var $rec : cs.DistributionRecordEntity
		For each ($rec; $line.records)
			var $equivalent : Real:=$rec.kits*$share
			$out.kits+=$equivalent
			If ($households[String($rec.householdID)]=Null)
				$households[String($rec.householdID)]:=True
				$out.households+=1
				$out.people+=$rec.household.members
			End if
			var $kit : cs.KitTypeEntity:=$line.request.kitType
			$sectors[$kit.sector]:=Num($sectors[$kit.sector])+$equivalent
			$centres[$line.request.centre.name]:=Num($centres[$line.request.centre.name])+$equivalent
		End for each
	End for each
	var $key : Text
	For each ($key; $sectors)
		$out.sectors.push({name: $key; kits: Round($sectors[$key]; 1)})
	End for each
	For each ($key; $centres)
		$out.centres.push({name: $key; kits: Round($centres[$key]; 1)})
	End for each
	$out.sectors:=$out.sectors.orderBy("kits desc")
	$out.centres:=$out.centres.orderBy("kits desc")
	$out.kits:=Round($out.kits; 0)
	return $out

// Where did a lot come from and where did every unit go?
Function trace($lotID : Integer) : Object
	var $lot : cs.LotEntity:=ds.Lot.get($lotID)
	var $out : Object:={lotNo: $lot.lotNo; item: $lot.item.name; warehouse: $lot.warehouse.name; source: $lot.source; status: $lot.status; expiry: cs.Fmt.me.date($lot.expiresOn); onHand: $lot.onHand; reserved: $lot.reserved; ledger: []; destinations: []; households: 0}
	var $m : cs.StockMovementEntity
	For each ($m; $lot.movements.orderBy("movedOn asc, ID asc"))
		$out.ledger.push({date: cs.Fmt.me.date($m.movedOn); kind: $m.kind; qty: $m.qty; ref: $m.ref; actor: $m.actor; reason: $m.reason})
	End for each
	var $a : cs.AllocationEntity
	For each ($a; $lot.allocations.query("status = :1"; "Dispatched").orderBy("shipmentLine.shipment.ref asc, ID asc"))
		var $line : cs.ShipmentLineEntity:=$a.shipmentLine
		var $households : Integer:=$line.records.length
		$out.destinations.push({shipment: $line.shipment.ref; status: $line.shipment.status; centre: $line.request.centre.name; request: $line.request.ref; units: $a.qty; households: $households})
		$out.households+=$households
	End for each
	return $out
