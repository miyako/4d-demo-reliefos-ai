// Distribution at the centre: who received what, from which delivery, with nothing unaccounted for.
property repeatDays : Integer

singleton Class constructor()
	This.repeatDays:=30

Function lineBalance($line : cs.ShipmentLineEntity) : Integer
	return $line.kitsReceived-$line.records.sum("kits")-$line.losses.sum("kits")

Function deliveredLines($centreID : Integer; $kitTypeID : Integer) : cs.ShipmentLineSelection
	return ds.ShipmentLine.query("request.centreID = :1 and request.kitTypeID = :2 and shipment.status = :3"; $centreID; $kitTypeID; "Delivered").orderBy("shipment.deliveredOn asc, ID asc")

// Reconciliation per kit type: received = distributed + lost + in stock.
Function reconcile($centreID : Integer) : Collection
	var $out : Collection:=[]
	var $kit : cs.KitTypeEntity
	For each ($kit; ds.KitType.all().orderBy("code"))
		var $lines : cs.ShipmentLineSelection:=This.deliveredLines($centreID; $kit.ID)
		If ($lines.length>0)
			var $received : Integer:=$lines.sum("kitsReceived")
			var $given : Integer:=$lines.records.sum("kits")
			var $lost : Integer:=$lines.losses.sum("kits")
			$out.push({kitTypeID: $kit.ID; kit: $kit.name; received: $received; distributed: $given; lost: $lost; stock: $received-$given-$lost})
		End if
	End for each
	return $out

Function lastReceipt($householdID : Integer; $kitTypeID : Integer; $day : Date) : cs.DistributionRecordEntity
	return ds.DistributionRecord.query("householdID = :1 and distribution.kitTypeID = :2 and receivedOn > :3"; $householdID; $kitTypeID; $day-This.repeatDays).first()

// Households not yet served in the current window, most vulnerable first.
Function queue($centreID : Integer; $kitTypeID : Integer; $day : Date) : Collection
	var $out : Collection:=[]
	var $h : cs.HouseholdEntity
	For each ($h; ds.Household.query("centreID = :1 and active = :2"; $centreID; True))
		If (This.lastReceipt($h.ID; $kitTypeID; $day)=Null)
			$out.push({householdID: $h.ID; code: $h.code; members: $h.members; flags: $h.flags; points: $h.vulnerability})
		End if
	End for each
	return $out.orderBy("points desc, code asc")

Function record($centreID : Integer; $kitTypeID : Integer; $householdIDs : Collection; $day : Date; $actor : Text) : Object
	var $me : cs.DistributionService:=This
	return cs.Db.me.atomic(Formula($me._record($centreID; $kitTypeID; $householdIDs; $day; $actor)))

Function _record($centreID : Integer; $kitTypeID : Integer; $householdIDs : Collection; $day : Date; $actor : Text) : Object
	If ($householdIDs.length=0)
		cs.Db.me.refuse("Select at least one household.")
	End if
	var $lines : cs.ShipmentLineSelection:=This.deliveredLines($centreID; $kitTypeID)
	var $stock : Integer:=$lines.sum("kitsReceived")-$lines.records.sum("kits")-$lines.losses.sum("kits")
	If ($householdIDs.length>$stock)
		cs.Db.me.refuse("Only "+String($stock)+" kits are in stock at this centre.")
	End if
	var $distribution : cs.DistributionEntity:=cs.Db.me.make(ds.Distribution; {ref: cs.Db.me.nextRef("DS"); centreID: $centreID; kitTypeID: $kitTypeID; heldOn: $day; actor: $actor})
	var $id : Integer
	var $i : Integer:=0
	var $line : cs.ShipmentLineEntity:=$lines.first()
	var $balance : Integer:=($line=Null) ? 0 : This.lineBalance($line)
	For each ($id; $householdIDs)
		var $h : cs.HouseholdEntity:=ds.Household.get($id)
		If ($h=Null) || ($h.centreID#$centreID) || (Not($h.active))
			cs.Db.me.refuse("A selected household is not registered at this centre.")
		End if
		If (This.lastReceipt($h.ID; $kitTypeID; $day)#Null)
			cs.Db.me.refuse($h.code+" already received this package in the last "+String(This.repeatDays)+" days.")
		End if
		// Oldest delivery first.
		While ($balance=0)
			$i+=1
			$line:=$lines[$i]
			$balance:=This.lineBalance($line)
		End while
		cs.Db.me.make(ds.DistributionRecord; {distributionID: $distribution.ID; householdID: $h.ID; shipmentLineID: $line.ID; kits: 1; receivedOn: $day})
		$balance-=1
	End for each
	cs.Db.me.log($day; "Distribution"; $distribution.ref; "Recorded"; $actor; String($householdIDs.length)+" households at "+$distribution.centre.name)
	return {ref: $distribution.ref; households: $householdIDs.length}

Function loss($centreID : Integer; $kitTypeID : Integer; $kits : Integer; $reason : Text; $day : Date; $actor : Text) : Object
	var $me : cs.DistributionService:=This
	return cs.Db.me.atomic(Formula($me._loss($centreID; $kitTypeID; $kits; $reason; $day; $actor)))

Function _loss($centreID : Integer; $kitTypeID : Integer; $kits : Integer; $reason : Text; $day : Date; $actor : Text) : Object
	var $lines : cs.ShipmentLineSelection:=This.deliveredLines($centreID; $kitTypeID)
	var $stock : Integer:=$lines.sum("kitsReceived")-$lines.records.sum("kits")-$lines.losses.sum("kits")
	If ($kits<1) || ($kits>$stock) || ($reason="")
		cs.Db.me.refuse("A loss needs a reason and between 1 and "+String($stock)+" kits.")
	End if
	var $left : Integer:=$kits
	var $line : cs.ShipmentLineEntity
	For each ($line; $lines)
		var $n : Integer:=This.lineBalance($line)
		$n:=($n>$left) ? $left : $n
		If ($n>0)
			cs.Db.me.make(ds.CentreLoss; {shipmentLineID: $line.ID; kits: $n; lostOn: $day; reason: $reason; actor: $actor})
			$left-=$n
		End if
	End for each
	cs.Db.me.log($day; "Centre"; ds.Centre.get($centreID).code; "Loss"; $actor; String($kits)+" kits: "+$reason)
	return {}
