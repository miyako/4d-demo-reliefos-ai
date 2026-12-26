// Documents are built from records into a plain model, stored as a numbered snapshot when issued,
// and printed from that snapshot, so a reprint shows exactly what was issued.
property pageBudget : Integer

singleton Class constructor()
	This.pageBudget:=752

Function types() : Object
	return {Waybill: "WB"; Accountability: "AR"; Impact: "IR"; Decision: "AD"; Trace: "LT"}

Function _doc($title : Text; $subtitle : Text; $left : Text; $right : Text) : Object
	return {org: "ReliefOS · Harbour Relief Alliance (fictional)"; title: $title; subtitle: $subtitle; left: $left; right: $right; rows: []; footer: ""; total: 0; figure: ""}

Function _row($doc : Object; $kind : Text; $cells : Collection)
	var $row : Object:={kind: $kind; c1: ""; c2: ""; c3: ""; c4: ""; c5: ""}
	var $i : Integer
	For ($i; 0; $cells.length-1)
		$row["c"+String($i+1)]:=String($cells[$i])
	End for
	$doc.rows.push($row)

Function waybill($s : cs.ShipmentEntity) : Object
	var $f : cs.Fmt:=cs.Fmt.me
	var $load : Object:=cs.LogisticsService.me.load($s)
	var $doc : Object:=This._doc("CONSIGNMENT WAYBILL"; $s.ref+" · "+$s.status; "Dispatched from\n"+$s.warehouse.name+"\n"+$s.warehouse.city+", Mozambique"; "Truck "+$s.truck.plate+" ("+$s.truck.name+")\nLoad "+$f.int($load.kg)+" kg · "+String($load.m3)+" m³\nDeparted "+$f.date($s.departedOn)+"\nExpected "+$f.date($s.etaOn))
	var $line : cs.ShipmentLineEntity
	For each ($line; $s.lines.orderBy("stopOrder"))
		var $c : cs.CentreEntity:=$line.request.centre
		var $route : Object:=cs.LogisticsService.me.route($s.warehouse; $c)
		This._row($doc; "h"; ["Stop "+String($line.stopOrder)+" · "+$c.name+", "+$c.province+" · "+String($route.km)+" km"+($route.estimate ? " (estimated)" : " by road")])
		This._row($doc; "th"; ["Goods and lot"; "Expiry"; "Unit"; "Quantity"; "Checked"])
		var $a : cs.AllocationEntity
		For each ($a; $line.allocations.orderBy("lot.item.name, lot.expiresOn"))
			This._row($doc; "tr"; [$a.lot.item.name+"  ["+$a.lot.lotNo+"]"; $f.date($a.lot.expiresOn); $a.lot.item.unit; $f.int($a.qty); "☐"])
		End for each
		This._row($doc; "total"; [String($line.kitsPlanned)+" × "+$line.request.kitType.name+"  ("+$line.request.ref+")"; ""; ""; ""; ""])
		If ($s.status="Delivered")
			This._row($doc; "note"; ["Received "+String($line.kitsReceived)+" of "+String($line.kitsPlanned)+(($line.shortReason="") ? "." : (" — "+$line.shortReason))])
		End if
		$doc.total+=$line.kitsPlanned
	End for each
	This._row($doc; "h"; ["Signatures"])
	var $role : Text
	For each ($role; ["Released by (warehouse)"; "Carried by (driver)"; "Received by (centre)"])
		This._row($doc; "note"; [""])
		This._row($doc; "tr"; [$role+" ______________________"; "Date ________"])
	End for each
	$doc.footer:="Count every line before signing. Report shortages with a reason."
	return $doc

Function accountability($c : cs.CentreEntity) : Object
	var $f : cs.Fmt:=cs.Fmt.me
	var $doc : Object:=This._doc("DISTRIBUTION ACCOUNTABILITY"; $c.name+" · "+$c.district+", "+$c.province; "Registered households: "+String($c.households.length)+"\nPopulation at site: "+$f.int($c.population); "Access: "+$c.access+"\n"+$c.accessNote)
	This._row($doc; "h"; ["Reconciliation"])
	This._row($doc; "th"; ["Relief package"; "Received"; "Handed out"; "Lost"; "In stock"])
	var $row : Object
	For each ($row; cs.DistributionService.me.reconcile($c.ID))
		This._row($doc; "tr"; [$row.kit; $f.int($row.received); $f.int($row.distributed); $f.int($row.lost); $f.int($row.stock)])
	End for each
	var $d : cs.DistributionEntity
	For each ($d; $c.distributions.orderBy("heldOn asc, ID asc"))
		This._row($doc; "h"; [$d.ref+" · "+$d.kitType.name+" · "+$f.date($d.heldOn)])
		This._row($doc; "th"; ["Household (pseudonymous)"; "People"; "Delivery"; "Kits"; "Signature"])
		var $rec : cs.DistributionRecordEntity
		For each ($rec; $d.records.orderBy("household.code"))
			This._row($doc; "tr"; [$rec.household.code+"  "+$rec.household.flags; String($rec.household.members); $rec.shipmentLine.shipment.ref; String($rec.kits); "______"])
			$doc.total+=$rec.kits
		End for each
	End for each
	This._row($doc; "total"; ["Total kits handed out"; ""; ""; $f.int($doc.total); ""])
	$doc.footer:="Households are identified by code only. Keep the name register separately and securely."
	return $doc

Function impact($donorID : Integer) : Object
	var $f : cs.Fmt:=cs.Fmt.me
	var $d : Object:=cs.ImpactService.me.donor($donorID)
	var $doc : Object:=This._doc("DONOR IMPACT REPORT"; $d.donor+" · "+$d.donorType; "Given "+$f.usd($d.given)+"\nCash "+$f.usd($d.cash)+"\nIn kind "+$f.usd($d.inKind); "Households reached "+$f.int($d.households)+"\nPeople "+$f.int($d.people)+"\nKit equivalents "+$f.int($d.kits))
	$doc.figure:=cs.Svg.me.bars($d.centres.slice(0; 8); 555; cs.Theme.me.tokens("Delta"; "Theme"; False))
	This._row($doc; "h"; ["Kit equivalents handed out, by centre"])
	This._row($doc; "fig"; [])
	This._row($doc; "h"; ["Where the money and goods are"])
	This._row($doc; "th"; ["Position (cost value)"; ""; ""; ""; "US$"])
	This._row($doc; "tr"; ["Committed to purchase orders"; ""; ""; ""; $f.int($d.committed)])
	This._row($doc; "tr"; ["Goods received into warehouses"; ""; ""; ""; $f.int($d.received)])
	This._row($doc; "tr"; ["Dispatched to centres"; ""; ""; ""; $f.int($d.dispatched)])
	This._row($doc; "tr"; ["Written off"; ""; ""; ""; $f.int($d.writtenOff)])
	This._row($doc; "total"; ["Still in stock"; ""; ""; ""; $f.int($d.onHand)])
	This._row($doc; "h"; ["By sector"])
	This._row($doc; "th"; ["Sector"; ""; ""; ""; "Kit equivalents"])
	var $s : Object
	For each ($s; $d.sectors)
		This._row($doc; "tr"; [$s.name; ""; ""; ""; String($s.kits)])
		$doc.total+=$s.kits
	End for each
	This._row($doc; "note"; ["Where a kit mixes several donors' goods, each is credited by value share."])
	$doc.footer:="Traced from donation to lot, shipment and household record."
	return $doc

Function decision($run : cs.AllocationRunEntity) : Object
	var $f : cs.Fmt:=cs.Fmt.me
	var $p : cs.PriorityPolicyEntity:=$run.policy
	var $stored : Object:=JSON Parse($run.decision)
	var $doc : Object:=This._doc("ALLOCATION DECISION RECORD"; $run.ref+" · "+$stored.warehouse+" · "+$f.date($run.runOn); "Policy "+$stored.policy+"\nUrgency "+$f.num($p.wUrgency; 2)+" · vulnerability "+$f.num($p.wVulnerability; 2)+"\nWaiting "+$f.num($p.wWaiting; 2)+" · deadline "+$f.num($p.wDeadline; 2); "Decided by "+$run.actor+"\nRequested "+$f.int($run.kitsRequested)+" kits\nAllocated "+$f.int($run.kitsAllocated)+" kits")
	This._row($doc; "th"; ["Request, centre and package"; "Score"; "Wanted"; "Given"; "Outcome"])
	var $row : Object
	For each ($row; $stored.rows)
		This._row($doc; "tr"; [$row.ref+"  "+$row.centre+" · "+$row.kit; $f.num($row.score; 1); String($row.wanted); String($row.kits); $row.reason])
		This._row($doc; "note"; ["     "+$row.why])
		$doc.total+=$row.kits
	End for each
	$doc.footer:="Recorded at the moment of commitment; later changes do not alter this record."
	return $doc

Function trace($lot : cs.LotEntity) : Object
	var $f : cs.Fmt:=cs.Fmt.me
	var $t : Object:=cs.ImpactService.me.trace($lot.ID)
	var $doc : Object:=This._doc("LOT TRACE AND RECALL DOSSIER"; $t.lotNo+" · "+$t.item; "Source\n"+$t.source+"\nWarehouse "+$t.warehouse; "Status "+$t.status+"\nExpiry "+$t.expiry+"\nOn hand "+$f.int($t.onHand)+"\nHouseholds reached "+$f.int($t.households))
	This._row($doc; "h"; ["Stock ledger"])
	This._row($doc; "th"; ["Movement and reference"; "Date"; "Units"; "By"; ""])
	var $m : Object
	For each ($m; $t.ledger)
		This._row($doc; "tr"; [$m.kind+"  "+$m.ref+(($m.reason="") ? "" : (" — "+$m.reason)); $m.date; $f.int($m.qty); $m.actor])
	End for each
	This._row($doc; "h"; ["Where the units went"])
	This._row($doc; "th"; ["Centre and request"; "Shipment"; "Units"; "Households"; "Status"])
	var $d : Object
	For each ($d; $t.destinations)
		This._row($doc; "tr"; [$d.centre+"  "+$d.request; $d.shipment; $f.int($d.units); String($d.households); $d.status])
		$doc.total+=$d.units
	End for each
	$doc.footer:="For a recall: hold the lot, then contact every centre listed above."
	return $doc

Function build($type : Text; $subjectID : Integer) : Object
	Case of
		: ($type="Waybill") && (ds.Shipment.get($subjectID)#Null)
			return This.waybill(ds.Shipment.get($subjectID))
		: ($type="Accountability") && (ds.Centre.get($subjectID)#Null)
			return This.accountability(ds.Centre.get($subjectID))
		: ($type="Impact") && (ds.Donor.get($subjectID)#Null)
			return This.impact($subjectID)
		: ($type="Decision") && (ds.AllocationRun.get($subjectID)#Null)
			return This.decision(ds.AllocationRun.get($subjectID))
		: ($type="Trace") && (ds.Lot.get($subjectID)#Null)
			return This.trace(ds.Lot.get($subjectID))
	End case
	return Null

// Issues a new version only when the content differs from the last one issued.
Function issue($type : Text; $subjectID : Integer; $day : Date; $actor : Text) : Object
	var $me : cs.DocumentService:=This
	return cs.Db.me.atomic(Formula($me._issue($type; $subjectID; $day; $actor)))

Function _issue($type : Text; $subjectID : Integer; $day : Date; $actor : Text) : Object
	var $model : Object:=This.build($type; $subjectID)
	If ($model=Null)
		cs.Db.me.refuse("Choose a record to document.")
	End if
	var $subject : Text:=$type+":"+String($subjectID)
	var $content : Text:=JSON Stringify($model)
	var $last : cs.IssuedDocEntity:=ds.IssuedDoc.query("subject = :1"; $subject).orderBy("version desc").first()
	If ($last#Null)
		var $previous : Object:=JSON Parse($last.snapshot)
		OB REMOVE($previous; "number")
		OB REMOVE($previous; "issued")
		OB REMOVE($previous; "version")
		If (Generate digest(JSON Stringify($previous); SHA256 digest)=Generate digest($content; SHA256 digest))
			return {number: $last.number; documentID: $last.ID; version: $last.version; reused: True}
		End if
	End if
	var $version : Integer:=($last=Null) ? 1 : ($last.version+1)
	var $number : Text:=cs.Db.me.nextRef(This.types()[$type])
	$model.number:=$number
	$model.issued:=cs.Fmt.me.date($day)
	$model.version:=$version
	var $e : cs.IssuedDocEntity:=cs.Db.me.make(ds.IssuedDoc; {number: $number; docType: $type; subject: $subject; version: $version; issuedOn: $day; actor: $actor; snapshot: JSON Stringify($model)})
	cs.Db.me.log($day; "Document"; $number; "Issued"; $actor; $type+" v"+String($version))
	return {number: $number; documentID: $e.ID; version: $version; reused: False}

Function model($documentID : Integer) : Object
	var $d : cs.IssuedDocEntity:=ds.IssuedDoc.get($documentID)
	return ($d=Null) ? Null : JSON Parse($d.snapshot)

Function rowHeight($row : Object) : Integer
	return ($row.kind="fig") ? 190 : (($row.kind="h") ? 28 : 17)

// Splits rows into pages; a heading is never left at the foot of a page.
Function paginate($doc : Object) : Collection
	var $pages : Collection:=[[]]
	var $used : Integer:=140
	var $row : Object
	var $head : Object:=Null
	var $i : Integer
	For ($i; 0; $doc.rows.length-1)
		$row:=$doc.rows[$i]
		var $need : Integer:=This.rowHeight($row)+((($row.kind="h") || ($row.kind="th")) ? 36 : 0)
		// A heading followed by a figure must not be stranded at the foot of a page.
		If ($row.kind="h") && ($i<($doc.rows.length-1))
			$need:=This.rowHeight($row)+((($doc.rows[$i+1].kind="fig") ? 190 : 36))
		End if
		If (($used+$need)>This.pageBudget)
			$pages.push([])
			$used:=140
			// Repeat the table header on a continuation page.
			If ($row.kind="tr") && ($head#Null)
				$pages[$pages.length-1].push($head)
				$used+=This.rowHeight($head)
			End if
		End if
		Case of
			: ($row.kind="th")
				$head:=$row
			: ($row.kind="h")
				$head:=Null
		End case
		$pages[$pages.length-1].push($row)
		$used+=This.rowHeight($row)
	End for
	return $pages

Function toPDF($documentID : Integer; $file : 4D.File) : Object
	var $doc : Object:=This.model($documentID)
	If ($doc=Null)
		return {success: False; message: "Unknown document."}
	End if
	Try
		If ($file.exists)
			$file.delete()
		End if
		SET PRINT OPTION(Paper option; "A4")
		SET PRINT OPTION(Destination option; 3; $file.platformPath)
		var $pages : Integer:=This._print($doc)
		If ($pages=0) || (Not($file.exists))
			return {success: False; message: "The PDF was not produced."}
		End if
		return {success: True; pages: $pages; path: $file.platformPath}
	Catch
		var $reason : Text:=Last errors[0].message
		CLOSE PRINTING JOB
		return {success: False; message: $reason}
	End try

Function preview($documentID : Integer)
	var $doc : Object:=This.model($documentID)
	If ($doc#Null)
		SET PRINT OPTION(Paper option; "A4")
		SET PRINT OPTION(Destination option; 1)  // undo the PDF destination of an earlier export
		SET PRINT PREVIEW(True)
		This._print($doc)
		SET PRINT PREVIEW(False)
	End if

Function _print($doc : Object) : Integer
	var $pages : Collection:=This.paginate($doc)
	OPEN PRINTING JOB
	If (OK=0)
		return 0
	End if
	var $n : Integer
	For ($n; 0; $pages.length-1)
		var $head : Object:={org: $doc.org; title: $doc.title; subtitle: $doc.subtitle; left: $doc.left; right: $doc.right; number: $doc.number; meta: "Issued "+$doc.issued+" · version "+String($doc.version)+" · page "+String($n+1)+" of "+String($pages.length)}
		Print form("DocHead"; $head)
		var $row : Object
		For each ($row; $pages[$n])
			Case of
				: ($row.kind="fig")
					Print form("DocFig"; {figure: cs.Svg.me.render($doc.figure)})
				: ($row.kind="h")
					Print form("DocSection"; $row)
				Else
					Print form("DocRow"; $row)
			End case
		End for each
		Print form("DocFoot"; {footer: $doc.footer; number: $doc.number})
		If ($n<($pages.length-1))
			PAGE BREAK(>)
		End if
	End for
	CLOSE PRINTING JOB
	return $pages.length
