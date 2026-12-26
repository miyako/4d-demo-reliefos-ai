// Consolidation of reservations into truck loads, and the shipment lifecycle.
singleton Class constructor()

Function km($lat1 : Real; $lon1 : Real; $lat2 : Real; $lon2 : Real) : Real
	var $rad : Real:=Pi/180
	var $x : Real:=($lon2-$lon1)*$rad*Cos((($lat1+$lat2)/2)*$rad)
	var $y : Real:=($lat2-$lat1)*$rad
	return 6371*Square root(($x*$x)+($y*$y))

Function nearestWarehouse($centre : cs.CentreEntity) : cs.WarehouseEntity
	var $best : cs.WarehouseEntity:=Null
	var $min : Real:=1000000000
	var $w : cs.WarehouseEntity
	For each ($w; ds.Warehouse.all().orderBy("code"))
		var $d : Real:=This.km($w.lat; $w.lon; $centre.lat; $centre.lon)
		If ($d<$min)
			$min:=$d
			$best:=$w
		End if
	End for each
	return $best

Function kitWeight($kit : cs.KitTypeEntity) : Object
	var $kg; $m3 : Real
	var $l : cs.KitLineEntity
	For each ($l; $kit.lines)
		$kg+=$l.qty*$l.item.weightKg
		$m3+=$l.qty*$l.item.volumeM3
	End for each
	return {kg: $kg; m3: $m3}

// Weight and volume of a shipment against its truck.
Function load($shipment : cs.ShipmentEntity) : Object
	var $kg; $m3 : Real
	var $line : cs.ShipmentLineEntity
	For each ($line; $shipment.lines)
		var $w : Object:=This.kitWeight($line.request.kitType)
		$kg+=$w.kg*$line.kitsPlanned
		$m3+=$w.m3*$line.kitsPlanned
	End for each
	var $truck : cs.TruckEntity:=$shipment.truck
	return {kg: Round($kg; 0); m3: Round($m3; 1); kgPct: Round(100*$kg/$truck.capacityKg; 0); m3Pct: Round(100*$m3/$truck.capacityM3; 0)}

// Packs every unshipped reservation of a warehouse into trucks, nearby centres together.
// A request that does not fit is split, and the remainder travels on the next truck.
Function consolidate($warehouseID : Integer; $day : Date; $actor : Text) : Object
	var $me : cs.LogisticsService:=This
	return cs.Db.me.atomic(Formula($me._consolidate($warehouseID; $day; $actor)))

Function _consolidate($warehouseID : Integer; $day : Date; $actor : Text) : Object
	var $warehouse : cs.WarehouseEntity:=ds.Warehouse.get($warehouseID)
	If ($warehouse=Null)
		cs.Db.me.refuse("Choose a warehouse.")
	End if
	var $queue : Collection:=[]
	var $r : cs.AidRequestEntity
	For each ($r; ds.Allocation.query("status = :1 and shipmentLineID = :2 and lot.warehouseID = :3"; "Reserved"; 0; $warehouseID).request)
		var $kits : Integer:=$r.reservedKits
		If ($kits>0) && ($r.centre.access#"Cut")
			var $w : Object:=This.kitWeight($r.kitType)
			var $km : Real:=This.km($warehouse.lat; $warehouse.lon; $r.centre.lat; $r.centre.lon)
			$queue.push({requestID: $r.ID; kits: $kits; kg: $w.kg; m3: $w.m3; km: Round($km; 0); bearing: Round(($r.centre.lat-$warehouse.lat)/($km+1); 1); urgency: $r.urgency; centreID: $r.centreID})
		End if
	End for each
	If ($queue.length=0)
		cs.Db.me.refuse("No reserved stock is waiting at this warehouse (cut-off centres are skipped).")
	End if
	$queue:=$queue.orderBy("bearing asc, km asc, urgency desc, requestID asc")
	var $trucks : Collection:=[]
	var $truck : cs.TruckEntity
	For each ($truck; ds.Truck.all().orderBy("capacityKg desc, plate asc"))
		If ($truck.shipments.query("status = :1 or status = :2 or status = :3"; "Planned"; "Loading"; "InTransit").length=0)
			$trucks.push($truck)
		End if
	End for each
	var $made : Collection:=[]
	var $shipment : cs.ShipmentEntity:=Null
	var $freeKg; $freeM3 : Real
	var $stop : Integer
	var $lastCentre : Integer
	var $item : Object
	var $t : Integer:=0
	var $left : Integer:=0
	For each ($item; $queue)
		var $remaining : Integer:=$item.kits
		While ($remaining>0)
			var $fit : Integer:=0
			If ($shipment#Null)
				var $byKg : Integer:=Int($freeKg/$item.kg)
				var $byM3 : Integer:=Int($freeM3/$item.m3)
				$fit:=($byKg<$byM3) ? $byKg : $byM3
				$fit:=($fit>$remaining) ? $remaining : $fit
			End if
			If ($fit<=0)
				If ($t>=$trucks.length)
					break
				End if
				$truck:=$trucks[$t]
				$t+=1
				$shipment:=cs.Db.me.make(ds.Shipment; {ref: cs.Db.me.nextRef("SH"); warehouseID: $warehouseID; truckID: $truck.ID; status: "Planned"; createdOn: $day})
				$made.push($shipment.ref)
				$freeKg:=$truck.capacityKg
				$freeM3:=$truck.capacityM3
				$stop:=0
				$lastCentre:=0
			Else
				// Several packages for one site are one stop.
				If ($item.centreID#$lastCentre)
					$stop+=1
					$lastCentre:=$item.centreID
				End if
				var $line : cs.ShipmentLineEntity:=cs.Db.me.make(ds.ShipmentLine; {shipmentID: $shipment.ID; requestID: $item.requestID; stopOrder: $stop; kitsPlanned: $fit})
				This._load($item.requestID; $line; $fit)
				$remaining-=$fit
				$freeKg-=$fit*$item.kg
				$freeM3-=$fit*$item.m3
			End if
		End while
		$left+=$remaining
		cs.AllocationService.me.refreshStatus(ds.AidRequest.get($item.requestID))
	End for each
	If ($made.length=0)
		cs.Db.me.refuse("No truck is free to carry the reserved stock.")
	End if
	var $ref : Text
	For each ($ref; $made)
		cs.Db.me.log($day; "Shipment"; $ref; "Planned"; $actor; "Consolidated at "+$warehouse.name)
	End for each
	return {shipments: $made; unloaded: $left}

// Moves $kits worth of each component from the request's free reservations onto a shipment line.
Function _load($requestID : Integer; $line : cs.ShipmentLineEntity; $kits : Integer)
	var $request : cs.AidRequestEntity:=ds.AidRequest.get($requestID)
	var $kl : cs.KitLineEntity
	For each ($kl; $request.kitType.lines)
		var $need : Integer:=$kl.qty*$kits
		var $a : cs.AllocationEntity
		For each ($a; $request.allocations.query("status = :1 and shipmentLineID = :2 and lot.itemID = :3"; "Reserved"; 0; $kl.itemID).orderBy("lot.expiresOn asc, ID asc"))
			If ($need=0)
				break
			End if
			$a.reload()
			If ($a.qty<=$need)
				$need-=$a.qty
			Else
				cs.Db.me.make(ds.Allocation; {requestID: $a.requestID; lotID: $a.lotID; runID: $a.runID; qty: $a.qty-$need; status: "Reserved"})
				$a.qty:=$need
				$need:=0
			End if
			$a.shipmentLineID:=$line.ID
			cs.Db.me.save($a)
		End for each
		If ($need>0)
			cs.Db.me.refuse("Reservation for "+$request.ref+" is incomplete; run the allocation again.")
		End if
	End for each

Function nextStatus($status : Text) : Text
	var $map : Object:={Planned: "Loading"; Loading: "InTransit"; InTransit: "Delivered"}
	return String($map[$status])

// receipts: collection of {lineID; received; reason}, used only when moving to Delivered.
Function advance($shipmentID : Integer; $to : Text; $receipts : Collection; $day : Date; $actor : Text) : Object
	var $me : cs.LogisticsService:=This
	return cs.Db.me.atomic(Formula($me._advance($shipmentID; $to; $receipts; $day; $actor)))

Function _advance($shipmentID : Integer; $to : Text; $receipts : Collection; $day : Date; $actor : Text) : Object
	var $s : cs.ShipmentEntity:=ds.Shipment.get($shipmentID)
	If ($s=Null)
		cs.Db.me.refuse("Choose a shipment.")
	End if
	$s.reload()
	If (This.nextStatus($s.status)#$to) && Not(($to="Cancelled") && (($s.status="Planned") || ($s.status="Loading")))
		cs.Db.me.refuse($s.ref+" is "+$s.status+" and cannot become "+$to+".")
	End if
	var $detail : Text:=""
	var $line : cs.ShipmentLineEntity
	var $a : cs.AllocationEntity
	Case of
		: ($to="InTransit")
			For each ($line; $s.lines)
				If ($line.request.centre.access="Cut")
					cs.Db.me.refuse("Road access to "+$line.request.centre.name+" is cut; the truck cannot leave.")
				End if
				For each ($a; $line.allocations)
					var $lot : cs.LotEntity:=$a.lot
					If ($lot.status#"Available") || ($lot.daysLeft($day)<=0)
						cs.Db.me.refuse("Lot "+$lot.lotNo+" is "+(($lot.status="Available") ? "expired" : $lot.status)+" and may not be dispatched.")
					End if
					cs.StockService.me.move($lot; "Dispatch"; -$a.qty; $day; $s.ref; $actor; "")
					$a.status:="Dispatched"
					cs.Db.me.save($a)
				End for each
			End for each
			$s.departedOn:=$day
			$s.etaOn:=$day+This.days($s)
			$detail:="ETA "+cs.Fmt.me.date($s.etaOn)
		: ($to="Delivered")
			If ($day<$s.departedOn)
				cs.Db.me.refuse("A delivery cannot be dated before departure.")
			End if
			For each ($line; $s.lines)
				var $receipt : Object:=($receipts=Null) ? Null : $receipts.query("lineID = :1"; $line.ID).first()
				var $got : Integer:=($receipt=Null) ? $line.kitsPlanned : $receipt.received
				If ($got<0) || ($got>$line.kitsPlanned)
					cs.Db.me.refuse("Received kits must be between 0 and the "+String($line.kitsPlanned)+" loaded.")
				End if
				If ($got<$line.kitsPlanned) && (String(($receipt=Null) ? "" : $receipt.reason)="")
					cs.Db.me.refuse("Every shortage needs a reason.")
				End if
				$line.kitsReceived:=$got
				$line.shortReason:=($got<$line.kitsPlanned) ? $receipt.reason : ""
				cs.Db.me.save($line)
				$detail+=(($got<$line.kitsPlanned) ? ($line.request.centre.name+" short "+String($line.kitsPlanned-$got)+" ("+$line.shortReason+"). ") : "")
			End for each
			$s.deliveredOn:=$day
			$detail:=($detail="") ? "Delivered in full." : $detail
		: ($to="Cancelled")
			For each ($line; $s.lines)
				For each ($a; $line.allocations)
					$a.shipmentLineID:=0
					cs.Db.me.save($a)
				End for each
				$line.kitsPlanned:=0
				cs.Db.me.save($line)
			End for each
			$detail:="Load returned to reserved stock."
	End case
	$s.status:=$to
	cs.Db.me.save($s)
	For each ($line; $s.lines)
		cs.AllocationService.me.refreshStatus($line.request)
	End for each
	cs.Db.me.log($day; "Shipment"; $s.ref; $to; $actor; $detail)
	return {status: $to}

// Whole travel days to the furthest stop, at 8 driving hours a day.
Function days($s : cs.ShipmentEntity) : Integer
	var $max : Real:=0
	var $line : cs.ShipmentLineEntity
	For each ($line; $s.lines)
		var $h : Real:=This.route($s.warehouse; $line.request.centre).hours
		$max:=($h>$max) ? $h : $max
	End for each
	return Int($max/8)+1

// Cached OpenStreetMap road route, or a clearly labelled straight-line estimate.
Function route($w : cs.WarehouseEntity; $c : cs.CentreEntity) : Object
	var $r : cs.RoadRouteEntity:=ds.RoadRoute.query("warehouseID = :1 and centreID = :2"; $w.ID; $c.ID).first()
	If ($r#Null)
		return {km: $r.km; hours: $r.hours; geometry: $r.geometry; estimate: False; source: $r.source; retrievedAt: $r.retrievedAt}
	End if
	var $km : Real:=Round(This.km($w.lat; $w.lon; $c.lat; $c.lon)*1.3; 0)
	return {km: $km; hours: Round($km/40; 1); geometry: ""; estimate: True; source: "Estimate: great circle × 1.3 at 40 km/h"; retrievedAt: ""}

// Weather warning along a shipment: heavy rain forecast at any stop in the next three days.
Function risk($s : cs.ShipmentEntity; $day : Date) : Text
	var $out : Collection:=[]
	var $line : cs.ShipmentLineEntity
	For each ($line; $s.lines)
		var $c : cs.CentreEntity:=$line.request.centre
		var $rain : cs.ForecastSelection:=$c.forecasts.query("day >= :1 and day <= :2 and rainMm >= :3"; $day; $day+3; 25)
		If ($rain.length>0)
			$out.push("Heavy rain at "+$c.name+" ("+String(Round($rain.max("rainMm"); 0))+" mm)")
		End if
		If ($c.access#"Open")
			$out.push($c.name+" access "+Lowercase($c.access))
		End if
	End for each
	return $out.distinct().join("; ")

Function crew($volunteerID : Integer; $shipmentID : Integer; $role : Text; $day : Date; $actor : Text) : Object
	var $me : cs.LogisticsService:=This
	return cs.Db.me.atomic(Formula($me._crew($volunteerID; $shipmentID; $role; $day; $actor)))

Function _crew($volunteerID : Integer; $shipmentID : Integer; $role : Text; $day : Date; $actor : Text) : Object
	var $v : cs.VolunteerEntity:=ds.Volunteer.get($volunteerID)
	var $s : cs.ShipmentEntity:=ds.Shipment.get($shipmentID)
	If ($v=Null) || ($s=Null) || ($s.status="Delivered") || ($s.status="Cancelled")
		cs.Db.me.refuse("Choose a volunteer and an open shipment.")
	End if
	If (Not($v.available))
		cs.Db.me.refuse($v.name+" is not available.")
	End if
	If ($v.assignments.query("shipment.status = :1 or shipment.status = :2 or shipment.status = :3"; "Planned"; "Loading"; "InTransit").length>0)
		cs.Db.me.refuse($v.name+" is already assigned to an open shipment.")
	End if
	cs.Db.me.make(ds.Assignment; {volunteerID: $v.ID; shipmentID: $s.ID; centreID: $s.lines.orderBy("stopOrder").first().request.centreID; role: $role; onDay: $day})
	cs.Db.me.log($day; "Shipment"; $s.ref; "Crew"; $actor; $v.name+" as "+$role)
	return {}

// Site names of a shipment in the order the truck visits them.
Function stopNames($shipment : cs.ShipmentEntity) : Collection
	var $names : Collection:=[]
	var $line : cs.ShipmentLineEntity
	For each ($line; $shipment.lines.orderBy("stopOrder asc, ID asc"))
		var $name : Text:=$line.request.centre.name
		If ($names.indexOf($name)<0)
			$names.push($name)
		End if
	End for each
	return $names
