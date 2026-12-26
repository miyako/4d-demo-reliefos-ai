// Global search over persisted records. All values are passed as query placeholders.
property householdLimit : Integer

singleton Class constructor()
	This.householdLimit:=200

Function kinds() : Collection
	return ["Everything"; "Requests"; "Shipments"; "Lots"; "Households"; "Centres"; "Donations"]

// criteria: {text; kind; status; province; from; to; urgency}
Function run($c : Object) : Collection
	var $out : Collection:=[]
	var $text : Text:="@"+String($c.text)+"@"
	var $from : Date:=cs.Fmt.me.asDate($c.from)
	var $to : Date:=cs.Fmt.me.asDate($c.to)
	$to:=($to=!00-00-00!) ? !2999-12-31! : $to
	var $status : Text:=String($c.status)
	var $kind : Text:=String($c.kind) || "Everything"
	var $province : Text:=String($c.province)
	var $minUrgency : Integer:=Num($c.urgency)
	var $e : 4D.Entity
	var $found : 4D.EntitySelection
	If ($kind="Everything") || ($kind="Requests")
		$found:=ds.AidRequest.query("(ref = :1 or centre.name = :1 or kitType.name = :1 or note = :1) and requestedOn >= :2 and requestedOn <= :3"; $text; $from; $to)
		If ($status#"")
			$found:=$found.query("status = :1"; $status)
		End if
		If ($province#"")
			$found:=$found.query("centre.province = :1"; $province)
		End if
		If ($minUrgency>0)
			$found:=$found.query("urgency >= :1"; $minUrgency)
		End if
		For each ($e; $found)
			$out.push({kind: "Request"; title: $e.ref+" · "+$e.centre.name; detail: String($e.kits)+" × "+$e.kitType.name+" · urgency "+String($e.urgency); status: $e.status; day: $e.requestedOn; page: 3; id: $e.ID})
		End for each
	End if
	If (($kind="Everything") || ($kind="Shipments")) && ($minUrgency=0)
		$found:=ds.Shipment.query("(ref = :1 or truck.plate = :1 or warehouse.name = :1 or lines.request.centre.name = :1) and createdOn >= :2 and createdOn <= :3"; $text; $from; $to)
		If ($status#"")
			$found:=$found.query("status = :1"; $status)
		End if
		If ($province#"")
			$found:=$found.query("lines.request.centre.province = :1"; $province)
		End if
		For each ($e; $found)
			$out.push({kind: "Shipment"; title: $e.ref+" · "+$e.truck.plate; detail: $e.warehouse.name+" → "+$e.lines.request.centre.extract("name").distinct().join(", "); status: $e.status; day: $e.createdOn; page: 4; id: $e.ID})
		End for each
	End if
	If (($kind="Everything") || ($kind="Lots")) && ($minUrgency=0) && ($province="")
		$found:=ds.Lot.query("(lotNo = :1 or item.name = :1 or item.sku = :1 or warehouse.name = :1 or donation.donor.name = :1) and receivedOn >= :2 and receivedOn <= :3"; $text; $from; $to)
		If ($status#"")
			$found:=$found.query("status = :1"; $status)
		End if
		For each ($e; $found)
			$out.push({kind: "Lot"; title: $e.lotNo+" · "+$e.item.name; detail: $e.warehouse.name+" · "+String($e.onHand)+" on hand · expiry "+cs.Fmt.me.date($e.expiresOn); status: $e.status; day: $e.receivedOn; page: 2; id: $e.ID})
		End for each
	End if
	If (($kind="Everything") && (String($c.text)#"") || ($kind="Households")) && ($minUrgency=0) && ($status="")
		$found:=ds.Household.query("(code = :1 or centre.name = :1) and registeredOn >= :2 and registeredOn <= :3"; $text; $from; $to)
		If ($province#"")
			$found:=$found.query("centre.province = :1"; $province)
		End if
		For each ($e; $found.orderBy("code").slice(0; This.householdLimit))
			$out.push({kind: "Household"; title: $e.code+" · "+$e.centre.name; detail: String($e.members)+" people · "+$e.flags; status: $e.active ? "Registered" : "Inactive"; day: $e.registeredOn; page: 5; id: $e.centreID})
		End for each
	End if
	If (($kind="Everything") || ($kind="Centres")) && ($minUrgency=0) && ($status="")
		$found:=ds.Centre.query("name = :1 or district = :1 or province = :1 or code = :1"; $text)
		If ($province#"")
			$found:=$found.query("province = :1"; $province)
		End if
		For each ($e; $found)
			$out.push({kind: "Centre"; title: $e.name+" · "+$e.code; detail: $e.district+", "+$e.province+" · access "+$e.access; status: $e.access; day: !00-00-00!; page: 5; id: $e.ID})
		End for each
	End if
	If (($kind="Everything") || ($kind="Donations")) && ($minUrgency=0) && ($status="") && ($province="")
		$found:=ds.Donation.query("(ref = :1 or donor.name = :1 or sector = :1 or note = :1) and receivedOn >= :2 and receivedOn <= :3"; $text; $from; $to)
		For each ($e; $found)
			$out.push({kind: "Donation"; title: $e.ref+" · "+$e.donor.name; detail: cs.Fmt.me.usd($e.amountUSD)+" · "+$e.sector; status: $e.kind; day: $e.receivedOn; page: 6; id: $e.donorID})
		End for each
	End if
	var $row : Object
	For each ($row; $out)
		$row.when:=cs.Fmt.me.date($row.day)
	End for each
	return $out.orderBy("day desc, title asc")

Function csv($rows : Collection) : Text
	var $lines : Collection:=["Kind,Record,Context,Status,Date"]
	var $row : Object
	For each ($row; $rows)
		var $cells : Collection:=[]
		var $value : Text
		For each ($value; [$row.kind; $row.title; $row.detail; $row.status; $row.when])
			// Neutralise spreadsheet formulas and quote every cell.
			$value:=(Position(Substring($value; 1; 1); "=+-@")>0) && ($value#"") && ($value#"—") ? ("'"+$value) : $value
			$cells.push("\""+Replace string($value; "\""; "\"\"")+"\"")
		End for each
		$lines.push($cells.join(","))
	End for each
	return $lines.join("\r\n")+"\r\n"
