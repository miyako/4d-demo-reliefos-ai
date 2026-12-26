Class extends Entity

Function get received() : Integer
	return This.shipmentLines.query("shipment.status = :1"; "Delivered").sum("kitsReceived")

Function get inTransit() : Integer
	return This.shipmentLines.query("shipment.status # :1 and shipment.status # :2"; "Delivered"; "Cancelled").sum("kitsPlanned")

// Kits reserved in a warehouse but not yet on a shipment.
Function get reservedKits() : Integer
	var $live : cs.AllocationSelection:=This.allocations.query("status = :1 and shipmentLineID = :2"; "Reserved"; 0)
	If ($live.length=0)
		return 0
	End if
	var $line : cs.KitLineEntity:=This.kitType.lines.orderBy("ID").first()
	var $qty : Integer:=0
	var $a : cs.AllocationEntity
	For each ($a; $live)
		If ($a.lot.itemID=$line.itemID)
			$qty+=$a.qty
		End if
	End for each
	return $qty\$line.qty

// Demand not yet covered by a delivery, a shipment or a reservation.
Function get outstanding() : Integer
	If (This.status="Cancelled")
		return 0
	End if
	var $left : Integer:=This.kits-This.received-This.inTransit-This.reservedKits
	return ($left>0) ? $left : 0
