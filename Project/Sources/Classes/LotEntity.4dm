Class extends Entity

// Quantities are derived from the movement ledger and live allocations, never stored.
Function get onHand() : Integer
	return This.movements.sum("qty")

Function get reserved() : Integer
	return This.allocations.query("status = :1"; "Reserved").sum("qty")

Function get free() : Integer
	return This.onHand-This.reserved

Function daysLeft($day : Date) : Integer
	return (This.expiresOn=!00-00-00!) ? 99999 : (This.expiresOn-$day)

// Usable for new allocation: released from quarantine and with enough shelf life to reach a household.
Function usable($day : Date) : Boolean
	return (This.status="Available") && (This.daysLeft($day)>=cs.StockService.me.minShelfDays)

Function get source() : Text
	var $d : cs.DonationEntity:=This.donation
	If ($d=Null)
		return "Unrecorded"
	End if
	return $d.donor.name+" · "+$d.ref+((This.purchaseLine=Null) ? " (in kind)" : (" via "+This.purchaseLine.order.ref))
