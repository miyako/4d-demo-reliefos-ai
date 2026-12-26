// Receiving, holding and writing off stock. Every quantity change is a ledger movement.
property minShelfDays : Integer

singleton Class constructor()
	This.minShelfDays:=7

Function move($lot : cs.LotEntity; $kind : Text; $qty : Integer; $day : Date; $ref : Text; $actor : Text; $reason : Text)
	If ($qty<0) && (($lot.onHand+$qty)<0)
		cs.Db.me.refuse("Lot "+$lot.lotNo+" holds only "+String($lot.onHand)+"; stock cannot go negative.")
	End if
	cs.Db.me.make(ds.StockMovement; {lotID: $lot.ID; kind: $kind; qty: $qty; movedOn: $day; ref: $ref; actor: $actor; reason: $reason})

Function newLot($values : Object; $qty : Integer; $actor : Text) : cs.LotEntity
	If ($qty<=0)
		cs.Db.me.refuse("A lot needs a positive quantity.")
	End if
	var $item : cs.ItemEntity:=ds.Item.get($values.itemID)
	If ($item=Null)
		cs.Db.me.refuse("Unknown item.")
	End if
	If ($item.shelfLifeDays>0) && ($values.expiresOn=!00-00-00!)
		cs.Db.me.refuse($item.name+" is perishable: an expiry date is required.")
	End if
	$values.lotNo:=cs.Db.me.nextRef("LOT")
	$values.status:=$values.status || "Available"
	var $lot : cs.LotEntity:=cs.Db.me.make(ds.Lot; $values)
	This.move($lot; "Receipt"; $qty; $values.receivedOn; $lot.lotNo; $actor; "")
	return $lot

// Goods given directly by a donor.
Function receiveInKind($donorID : Integer; $warehouseID : Integer; $itemID : Integer; $qty : Integer; $expiresOn : Date; $day : Date; $actor : Text) : Object
	var $me : cs.StockService:=This
	return cs.Db.me.atomic(Formula($me._inKind($donorID; $warehouseID; $itemID; $qty; $expiresOn; $day; $actor)))

Function _inKind($donorID : Integer; $warehouseID : Integer; $itemID : Integer; $qty : Integer; $expiresOn : Date; $day : Date; $actor : Text) : Object
	var $item : cs.ItemEntity:=ds.Item.get($itemID)
	If (ds.Donor.get($donorID)=Null) || ($item=Null) || (ds.Warehouse.get($warehouseID)=Null)
		cs.Db.me.refuse("Choose a donor, a warehouse and an item.")
	End if
	If ($expiresOn#!00-00-00!) && ($expiresOn<=$day)
		cs.Db.me.refuse("Expired goods cannot be received into stock.")
	End if
	var $donation : cs.DonationEntity:=cs.Db.me.make(ds.Donation; {ref: cs.Db.me.nextRef("DN"); donorID: $donorID; kind: "InKind"; receivedOn: $day; amountUSD: Round($qty*$item.unitCost; 2); sector: $item.category; note: "In-kind "+$item.name})
	var $lot : cs.LotEntity:=This.newLot({itemID: $itemID; warehouseID: $warehouseID; donationID: $donation.ID; receivedOn: $day; expiresOn: $expiresOn; unitCost: $item.unitCost}; $qty; $actor)
	cs.Db.me.log($day; "Lot"; $lot.lotNo; "Received"; $actor; String($qty)+" "+$item.unit+" "+$item.name+" in kind, "+$donation.ref)
	return {lotID: $lot.ID; lotNo: $lot.lotNo; donation: $donation.ref}

// Orders items against a cash donation; refuses to spend more than the donation holds.
Function order($supplierID : Integer; $donationID : Integer; $warehouseID : Integer; $lines : Collection; $day : Date; $actor : Text) : Object
	var $me : cs.StockService:=This
	return cs.Db.me.atomic(Formula($me._order($supplierID; $donationID; $warehouseID; $lines; $day; $actor)))

Function uncommitted($donation : cs.DonationEntity) : Real
	var $spent : Real:=0
	var $line : cs.PurchaseLineEntity
	For each ($line; $donation.orders.query("status # :1"; "Cancelled").lines)
		$spent+=$line.qty*$line.unitCost
	End for each
	return Round($donation.amountUSD-$spent; 2)

Function _order($supplierID : Integer; $donationID : Integer; $warehouseID : Integer; $lines : Collection; $day : Date; $actor : Text) : Object
	var $supplier : cs.SupplierEntity:=ds.Supplier.get($supplierID)
	var $donation : cs.DonationEntity:=ds.Donation.get($donationID)
	If ($supplier=Null) || ($donation=Null) || ($donation.kind#"Cash") || ($lines.length=0)
		cs.Db.me.refuse("An order needs a supplier, a cash donation and at least one line.")
	End if
	var $cost : Real:=0
	var $line : Object
	For each ($line; $lines)
		If ($line.qty<=0)
			cs.Db.me.refuse("Order quantities must be positive.")
		End if
		$cost+=$line.qty*ds.Item.get($line.itemID).unitCost
	End for each
	If ($cost>This.uncommitted($donation))
		cs.Db.me.refuse("The order costs "+cs.Fmt.me.usd($cost)+" but "+$donation.ref+" has "+cs.Fmt.me.usd(This.uncommitted($donation))+" uncommitted.")
	End if
	var $po : cs.PurchaseOrderEntity:=cs.Db.me.make(ds.PurchaseOrder; {ref: cs.Db.me.nextRef("PO"); supplierID: $supplierID; donationID: $donationID; warehouseID: $warehouseID; status: "Ordered"; orderedOn: $day; expectedOn: $day+$supplier.leadDays})
	For each ($line; $lines)
		cs.Db.me.make(ds.PurchaseLine; {purchaseOrderID: $po.ID; itemID: $line.itemID; qty: $line.qty; unitCost: ds.Item.get($line.itemID).unitCost})
	End for each
	cs.Db.me.log($day; "Order"; $po.ref; "Ordered"; $actor; cs.Fmt.me.usd($cost)+" from "+$supplier.name)
	return {orderID: $po.ID; ref: $po.ref; cost: $cost}

// Books every ordered line into a lot. A second receipt of the same order is refused.
Function receiveOrder($orderID : Integer; $day : Date; $actor : Text) : Object
	var $me : cs.StockService:=This
	return cs.Db.me.atomic(Formula($me._receive($orderID; $day; $actor)))

Function _receive($orderID : Integer; $day : Date; $actor : Text) : Object
	var $po : cs.PurchaseOrderEntity:=ds.PurchaseOrder.get($orderID)
	If ($po=Null)
		cs.Db.me.refuse("Unknown order.")
	End if
	$po.reload()
	If ($po.status#"Ordered")
		cs.Db.me.refuse($po.ref+" is "+$po.status+" and cannot be received.")
	End if
	var $line : cs.PurchaseLineEntity
	var $lots : Integer:=0
	For each ($line; $po.lines)
		var $expires : Date:=!00-00-00!
		If ($line.item.shelfLifeDays>0)
			$expires:=$day+$line.item.shelfLifeDays
		End if
		This.newLot({itemID: $line.itemID; warehouseID: $po.warehouseID; donationID: $po.donationID; purchaseLineID: $line.ID; receivedOn: $day; expiresOn: $expires; unitCost: $line.unitCost}; $line.qty; $actor)
		$lots+=1
	End for each
	$po.status:="Received"
	$po.receivedOn:=$day
	cs.Db.me.save($po)
	cs.Db.me.log($day; "Order"; $po.ref; "Received"; $actor; String($lots)+" lots booked into "+$po.warehouse.name)
	return {lots: $lots}

// Quarantine / Block / release. Blocking releases nothing silently: reserved stock must be unallocated first.
Function setStatus($lotID : Integer; $status : Text; $reason : Text; $day : Date; $actor : Text) : Object
	var $me : cs.StockService:=This
	return cs.Db.me.atomic(Formula($me._setStatus($lotID; $status; $reason; $day; $actor)))

Function _setStatus($lotID : Integer; $status : Text; $reason : Text; $day : Date; $actor : Text) : Object
	var $lot : cs.LotEntity:=ds.Lot.get($lotID)
	If ($lot=Null) || (["Available"; "Quarantine"; "Blocked"].indexOf($status)<0)
		cs.Db.me.refuse("Choose a lot and a valid status.")
	End if
	$lot.reload()
	If ($lot.status="WrittenOff")
		cs.Db.me.refuse("A written-off lot cannot be reinstated.")
	End if
	If ($status="Available") && ($lot.daysLeft($day)<=0)
		cs.Db.me.refuse("Lot "+$lot.lotNo+" has expired and cannot be released.")
	End if
	If ($status#"Available") && ($reason="")
		cs.Db.me.refuse("Give a reason for holding the lot.")
	End if
	// Holding a lot drops its reservations so the requests go back into demand.
	var $freed : Integer:=0
	If ($status#"Available")
		$freed:=cs.AllocationService.me.releaseLot($lot; $day; $actor)
	End if
	$lot.status:=$status
	$lot.note:=$reason
	cs.Db.me.save($lot)
	cs.Db.me.log($day; "Lot"; $lot.lotNo; $status; $actor; $reason+(($freed>0) ? (" — "+String($freed)+" reserved units released") : ""))
	return {freed: $freed}

Function writeOff($lotID : Integer; $reason : Text; $day : Date; $actor : Text) : Object
	var $me : cs.StockService:=This
	return cs.Db.me.atomic(Formula($me._writeOff($lotID; $reason; $day; $actor)))

Function _writeOff($lotID : Integer; $reason : Text; $day : Date; $actor : Text) : Object
	var $lot : cs.LotEntity:=ds.Lot.get($lotID)
	If ($lot=Null) || ($reason="")
		cs.Db.me.refuse("A write-off needs a lot and a reason.")
	End if
	$lot.reload()
	If ($lot.status="WrittenOff")
		cs.Db.me.refuse($lot.lotNo+" is already written off.")
	End if
	cs.AllocationService.me.releaseLot($lot; $day; $actor)
	var $qty : Integer:=$lot.onHand
	If ($qty>0)
		This.move($lot; "WriteOff"; -$qty; $day; $lot.lotNo; $actor; $reason)
	End if
	$lot.status:="WrittenOff"
	$lot.note:=$reason
	cs.Db.me.save($lot)
	cs.Db.me.log($day; "Lot"; $lot.lotNo; "WrittenOff"; $actor; String($qty)+" units: "+$reason)
	return {qty: $qty}

// Stock position per item for a warehouse (0 = all): on hand, reserved, free and expiring within 60 days.
Function position($warehouseID : Integer; $day : Date) : Collection
	var $out : Collection:=[]
	var $item : cs.ItemEntity
	For each ($item; ds.Item.all().orderBy("category, name"))
		var $lots : cs.LotSelection:=$item.lots
		If ($warehouseID>0)
			$lots:=$lots.query("warehouseID = :1"; $warehouseID)
		End if
		var $row : Object:={itemID: $item.ID; item: $item.name; category: $item.category; unit: $item.unit; onHand: 0; reserved: 0; free: 0; expiring: 0; held: 0}
		var $lot : cs.LotEntity
		For each ($lot; $lots)
			var $on : Integer:=$lot.onHand
			var $res : Integer:=$lot.reserved
			$row.onHand+=$on
			$row.reserved+=$res
			If ($lot.usable($day))
				$row.free+=$on-$res
				$row.expiring+=($lot.daysLeft($day)<=60) ? $on : 0
			Else
				$row.held+=$on
			End if
		End for each
		$out.push($row)
	End for each
	return $out
