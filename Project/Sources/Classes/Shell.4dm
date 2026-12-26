// Controller of the application shell. Business rules live in the service classes;
// this class gathers input, calls them and presents the outcome.

property alert; alerts; allocMessage; appname; bulletin; bulletinSource; bulletins; cFacts; cTitle; capture; centreID; centreItem; centres; coveragePic; crumb; ddAccent; ddAppearance; ddDensity; ddDistKit; ddHistory; ddKind; ddLanding; ddLoadWh; ddLotStatus; ddOrder; ddPolicy; ddProvince; ddReqStatus; ddSaved; ddShStatus; ddSimWh; ddStatus; ddTheme; ddUrgency; ddVolunteer; ddWarehouse; distMessage; dnFacts; dnTile1; dnTile2; dnTile3; dnTile4; dnTitle; documentItem; documents; donorID; donorItem; donorPic; donors; expiryPic; feedMessage; feeds; fromDate; gifts; globalText; kitIDs; lastRunID; ledger; lotFacts; lotID; lotItem; lotTitle; lots; mapPic; operator; orderIDs; page; picked; pipePic; policyIDs; policyText; position; q; queue; queueTitle; recon; requestID; requestItem; requests; result; resultCount; results; scheme; shLines; shMessage; shPic; shRisk; shSub; shTitle; shipmentID; shipmentItem; shipments; shortages; showBulletins; showMap; sim; simItem; simRows; simSummary; stockLeft; stockMessage; tile1; tile2; tile3; tile4; tile5; title; toDate; tourStep; tourText; tourTitle; volunteerIDs; warehouses : Variant

Class constructor()
	This.page:=1
	This.tourStep:=-1
	This.capture:=Null
	This.centreID:=0
	This.shipmentID:=0
	This.lotID:=0
	This.donorID:=0
	This.sim:=Null

Function prefs() : Object
	return cs.Prefs.me.data()

Function today() : Date
	return Current date

Function actor() : Text
	return String(This.prefs().operator)

Function drop($values : Collection; $current : Variant) : Object
	var $i : Integer:=$values.indexOf($current)
	$i:=($i<0) ? 0 : $i
	return {values: $values; index: $i; currentValue: ($values.length=0) ? "" : $values[$i]}

Function choice($drop : Object) : Text
	If ($drop=Null) || ($drop.index<0) || ($drop.index>=$drop.values.length)
		return ""
	End if
	return String($drop.values[$drop.index])

Function pickID($drop : Object; $ids : Collection) : Integer
	return (($drop=Null) || ($drop.index<0) || ($drop.index>=$ids.length)) ? 0 : $ids[$drop.index]

// ---------------------------------------------------------------- events
Function onFormEvent($event : Object)
	var $name : Text:=String($event.objectName)
	Case of
		: ($event.code=On Load)
			This.start()
			If (This.capture#Null)
				SET TIMER(90)
			End if
		: ($event.code=On Timer)
			This.captureStep()
		: ($event.code=On Activate)
			// Re-apply runtime colours if the OS appearance changed while the window was in the background.
			If (FORM Get color scheme#This.scheme)
				This.refresh()
				This.applyTheme()
			End if
		: ($event.code=On Close Box)
			CANCEL
		: ($event.code=On Clicked)
			This.clicked($name)
		: ($event.code=On Data Change)
			This.changed($name)
		: ($event.code=On Selection Change)
			This.selected($name)
		: ($event.code=On Double Clicked)
			This.opened($name)
	End case

Function start()
	This.warehouses:=ds.Warehouse.all().orderBy("code").toCollection("ID,name,city")
	var $names : Collection:=This.warehouses.extract("name")
	This.ddWarehouse:=This.drop(["All warehouses"].combine($names); "All warehouses")
	This.ddLotStatus:=This.drop(["Any status"; "Available"; "Quarantine"; "Blocked"; "WrittenOff"]; "Any status")
	This.ddSimWh:=This.drop($names; $names[0])
	var $policies : cs.PriorityPolicySelection:=ds.PriorityPolicy.query("code # :1"; "BALANCED-1").orderBy("ID")
	This.policyIDs:=$policies.extract("ID")
	This.ddPolicy:=This.drop($policies.toCollection("name,version").map(Formula($1.value.name+" · v"+String($1.value.version))); "")
	This.ddReqStatus:=This.drop(["Open requests"; "Submitted"; "Approved"; "PartiallyAllocated"; "Allocated"; "Fulfilled"; "Cancelled"]; "Open requests")
	This.ddShStatus:=This.drop(["Open shipments"; "All shipments"; "Planned"; "Loading"; "InTransit"; "Delivered"; "Cancelled"]; "Open shipments")
	This.ddKind:=This.drop(cs.SearchService.me.kinds(); "Everything")
	This.ddStatus:=This.drop(["Any status"; "Submitted"; "Approved"; "PartiallyAllocated"; "Allocated"; "Fulfilled"; "Planned"; "Loading"; "InTransit"; "Delivered"; "Available"; "Quarantine"; "Blocked"; "WrittenOff"]; "Any status")
	This.ddProvince:=This.drop(["Any province"].combine(ds.Centre.all().distinct("province")); "Any province")
	This.ddUrgency:=This.drop(["Any urgency"; "2 and above"; "3 and above"; "4 and above"; "5 only"]; "Any urgency")
	This.q:=""
	This.fromDate:=!00-00-00!
	This.toDate:=!00-00-00!
	This.loadSettings()
	This.tour(-1)
	This.go(Num(This.prefs().landingPage))

Function titles() : Collection
	return ["Operations"; "Warehouses"; "Allocation"; "Shipments"; "Distribution"; "Donors"; "Search"; "Settings"]

Function go($page : Integer)
	This.page:=(($page<1) || ($page>8)) ? 1 : $page
	FORM GOTO PAGE(This.page)
	This.title:=This.titles()[This.page-1]
	This.crumb:="ReliefOS ▸ "+This.title+"   ·   "+cs.Fmt.me.date(This.today())+"   ·   "+This.actor()
	This.refresh()
	This.applyTheme()

Function refresh()
	Case of
		: (This.page=1)
			This.loadBoard()
		: (This.page=2)
			This.loadStock()
		: (This.page=3)
			This.loadAllocation()
		: (This.page=4)
			This.loadShipments()
		: (This.page=5)
			This.loadDistribution()
		: (This.page=6)
			This.loadDonors()
		: (This.page=7)
			This.search(False)
		: (This.page=8)
			This.loadSettings()
	End case

Function tokens() : Object
	var $p : Object:=This.prefs()
	return cs.Theme.me.tokens($p.theme; $p.accent; cs.Theme.me.isDark($p.appearance; FORM Get color scheme))

Function applyTheme()
	var $p : Object:=This.prefs()
	SET APPLICATION COLOR SCHEME(($p.appearance="System") ? "inherited" : Lowercase($p.appearance))
	var $t : Object:=This.tokens()
	This.scheme:=FORM Get color scheme
	ARRAY TEXT($names; 0)
	FORM GET OBJECTS($names)
	var $i : Integer
	For ($i; 1; Size of array($names))
		var $n : Text:=$names{$i}
		var $prefix : Text:=Substring($n; 1; Position("_"; $n))
		Case of
			: ($n="bg_page")
				OBJECT SET RGB COLORS(*; $n; $t.page; $t.page)
			: ($prefix="side_")
				OBJECT SET RGB COLORS(*; $n; $t.side; $t.side)
			: ($prefix="card_")
				OBJECT SET RGB COLORS(*; $n; $t.line; $t.card)
			: ($prefix="navbar_")
				OBJECT SET RGB COLORS(*; $n; $t.accent; $t.accent)
				OBJECT SET VISIBLE(*; $n; $n=("navbar_"+String(This.page)))
			: ($prefix="navt_")
				OBJECT SET RGB COLORS(*; $n; ($n=("navt_"+String(This.page))) ? $t.sideText : $t.sideMuted; "transparent")
				OBJECT SET FONT STYLE(*; $n; ($n=("navt_"+String(This.page))) ? Bold : Plain)
			: ($prefix="stx_")
				OBJECT SET RGB COLORS(*; $n; $t.sideText; "transparent")
			: ($prefix="smu_")
				OBJECT SET RGB COLORS(*; $n; $t.sideMuted; "transparent")
			: ($prefix="tx_")
				OBJECT SET RGB COLORS(*; $n; $t.ink; "transparent")
			: ($prefix="mu_")
				OBJECT SET RGB COLORS(*; $n; $t.muted; "transparent")
			: ($prefix="ac_")
				OBJECT SET RGB COLORS(*; $n; $t.accent; "transparent")
			: ($prefix="cb_")
				OBJECT SET RGB COLORS(*; $n; $t.ink; "transparent")
			: ($prefix="lb_") && (Not(Match regex("_[ch]\\d+$"; $n; 1)))
				OBJECT SET RGB COLORS(*; $n; $t.ink; $t.card; $t.alt)
				LISTBOX SET ROWS HEIGHT(*; $n; ($p.density="Compact") ? 20 : 26; lk pixels)
		End case
	End for

// Selects the row of a collection list box that carries $id, or none.
Function reselect($list : Text; $rows : Collection; $id : Integer)
	var $pos : Integer:=$rows.extract("id").indexOf($id)
	LISTBOX SELECT ROW(*; $list; ($pos<0) ? 0 : ($pos+1); ($pos<0) ? lk remove from selection : lk replace selection)
	If ($pos>=0)
		OBJECT SET SCROLL POSITION(*; $list; $pos+1)
	End if

Function say($property : Text; $result : Object; $done : Text)
	This[$property]:=$result.success ? $done : String($result.message)
	If (Not($result.success))
		BEEP
	End if

// ---------------------------------------------------------------- 1 operations
Function loadBoard()
	var $day : Date:=This.today()
	var $t : Object:=This.tokens()
	var $tiles : Object:=cs.InsightService.me.tiles($day)
	This.tile1:=cs.Fmt.me.int($tiles.outstanding)
	This.tile2:=$tiles.coverage
	This.tile3:=String($tiles.inTransit)
	This.tile4:=String($tiles.expiring)
	This.tile5:=cs.Fmt.me.int($tiles.households)
	This.pipePic:=cs.Svg.me.pipeline(cs.InsightService.me.pipeline($day); 1048; $t)
	This.mapPic:=cs.Svg.me.map(648; 510; This.centreID; $day; $t)
	This.alerts:=cs.InsightService.me.exceptions($day)
	This.alert:=Null
	var $rows : Collection:=[]
	var $b : cs.BulletinEntity
	For each ($b; ds.Bulletin.all().orderBy("publishedOn desc").slice(0; 20))
		$rows.push({date: cs.Fmt.me.date($b.publishedOn); title: $b.title; link: $b.link})
	End for each
	This.bulletins:=$rows
	var $any : cs.BulletinEntity:=ds.Bulletin.all().first()
	This.bulletinSource:=($any=Null) ? "No bulletins yet — refresh them in Settings." : ("ReliefWeb, retrieved "+Substring($any.retrievedAt; 1; 10))
	OBJECT SET VISIBLE(*; "pic_map"; This.prefs().showMap)
	OBJECT SET VISIBLE(*; "lb_bulletins"; This.prefs().showBulletins)

Function mapClick()
	var $id : Text:=SVG Find element ID by coordinates(*; "pic_map"; MouseX; MouseY)
	Case of
		: ($id="c_@")
			This.centreID:=Num(Substring($id; 3))
			This.go(5)
		: ($id="s_@")
			This.openShipment(Num(Substring($id; 3)))
		: ($id="w_@")
			var $w : cs.WarehouseEntity:=ds.Warehouse.get(Num(Substring($id; 3)))
			This.ddWarehouse:=This.drop(This.ddWarehouse.values; $w.name)
			This.go(2)
	End case

Function pipeClick()
	var $id : Text:=SVG Find element ID by coordinates(*; "pic_pipe"; MouseX; MouseY)
	If ($id="p_@")
		This.go(Num(Substring($id; 3; 1)))
	End if

Function openRecord($page : Integer; $id : Integer)
	Case of
		: ($page=2)
			This.ddWarehouse:=This.drop(This.ddWarehouse.values; "All warehouses")
			This.ddLotStatus:=This.drop(This.ddLotStatus.values; "Any status")
			This.lotID:=$id
		: ($page=4)
			This.openShipment($id)
			return
		: ($page=5)
			This.centreID:=$id
		: ($page=6)
			This.donorID:=$id
		: ($page=3)
			var $r : cs.AidRequestEntity:=ds.AidRequest.get($id)
			This.ddReqStatus:=This.drop(This.ddReqStatus.values; (($r.status="Fulfilled") || ($r.status="Cancelled")) ? $r.status : "Open requests")
			var $w : cs.WarehouseEntity:=cs.LogisticsService.me.nearestWarehouse($r.centre)
			This.ddSimWh:=This.drop(This.ddSimWh.values; $w.name)
			This.requestID:=$id
	End case
	This.go($page)

// ---------------------------------------------------------------- 2 warehouses
Function warehouseID() : Integer
	var $i : Integer:=This.ddWarehouse.index
	return ($i<=0) ? 0 : This.warehouses[$i-1].ID

Function loadStock()
	var $day : Date:=This.today()
	var $wh : Integer:=This.warehouseID()
	This.position:=cs.StockService.me.position($wh; $day)
	var $lots : cs.LotSelection:=ds.Lot.all()
	If ($wh>0)
		$lots:=$lots.query("warehouseID = :1"; $wh)
	End if
	If (This.ddLotStatus.index>0)
		$lots:=$lots.query("status = :1"; This.choice(This.ddLotStatus))
	End if
	var $rows : Collection:=[]
	var $all : Collection:=[]
	var $lot : cs.LotEntity
	For each ($lot; $lots.orderBy("lotNo"))
		var $on : Integer:=$lot.onHand
		$all.push({daysLeft: $lot.daysLeft($day); onHand: $on})
		$rows.push({id: $lot.ID; lotNo: $lot.lotNo; item: $lot.item.name; store: $lot.warehouse.city; onHand: $on; free: $on-$lot.reserved; expiry: cs.Fmt.me.date($lot.expiresOn); status: (($lot.daysLeft($day)<=0) && ($on>0)) ? "EXPIRED" : $lot.status; sort: ($on>0) ? $lot.daysLeft($day) : 100000})
	End for each
	This.lots:=$rows.orderBy("sort asc")
	This.expiryPic:=cs.Svg.me.expiry($all; 500; 140; This.tokens())
	var $orders : cs.PurchaseOrderSelection:=ds.PurchaseOrder.query("status = :1"; "Ordered").orderBy("ref")
	This.orderIDs:=$orders.extract("ID")
	var $labels : Collection:=[]
	var $po : cs.PurchaseOrderEntity
	For each ($po; $orders)
		$labels.push($po.ref+" · "+$po.supplier.name+" → "+$po.warehouse.city)
	End for each
	This.ddOrder:=This.drop(($labels.length=0) ? ["No order on the way"] : $labels; "")
	OBJECT SET ENABLED(*; "btn_receive"; $labels.length>0)
	If (ds.Lot.get(This.lotID)=Null) && (This.lots.length>0)
		This.lotID:=This.lots[0].id
	End if
	This.loadLot()
	This.reselect("lb_lots"; This.lots; This.lotID)

Function loadLot()
	var $lot : cs.LotEntity:=ds.Lot.get(This.lotID)
	If ($lot=Null)
		This.lotTitle:="No lot in this view"
		This.lotFacts:=""
		This.ledger:=[]
		return
	End if
	var $t : Object:=cs.ImpactService.me.trace($lot.ID)
	This.lotTitle:=$t.lotNo+" · "+$t.item
	This.lotFacts:="Source: "+$t.source+"\n"+$t.warehouse+"\nStatus "+$t.status+" · expiry "+$t.expiry+"\nOn hand "+String($t.onHand)+" · reserved "+String($t.reserved)+"\nReached "+String($t.households)+" households"+(($lot.note="") ? "" : ("\nNote: "+$lot.note))
	var $rows : Collection:=$t.ledger.copy()
	var $d : Object
	For each ($d; $t.destinations)
		$rows.push({date: "→ "+$d.centre; kind: $d.shipment; qty: $d.units; ref: $d.status})
	End for each
	This.ledger:=$rows

Function holdLot($status : Text)
	var $reason : Text:=""
	If ($status#"Available")
		$reason:=Request("Why hold this lot? Its reservations will be released."; ""; $status; "Cancel")
		If (OK=0)
			return
		End if
	End if
	var $result : Object:=cs.StockService.me.setStatus(This.lotID; $status; $reason; This.today(); This.actor())
	This.loadStock()
	This.say("stockMessage"; $result; "Lot is now "+$status+".")

Function writeOff()
	var $lot : cs.LotEntity:=ds.Lot.get(This.lotID)
	If ($lot=Null)
		return
	End if
	CONFIRM("Write off all "+String($lot.onHand)+" units of "+$lot.lotNo+"? This cannot be undone."; "Write off"; "Cancel")
	If (OK=1)
		var $result : Object:=cs.StockService.me.writeOff($lot.ID; ($lot.daysLeft(This.today())<=0) ? "Expired" : "Damaged"; This.today(); This.actor())
		This.loadStock()
		This.say("stockMessage"; $result; "Written off and recorded in the ledger.")
	End if

Function receiveOrder()
	var $result : Object:=cs.StockService.me.receiveOrder(This.pickID(This.ddOrder; This.orderIDs); This.today(); This.actor())
	This.loadStock()
	This.say("stockMessage"; $result; "Order received: "+String($result.lots)+" lots booked.")

Function giftDialog()
	var $donors : cs.DonorSelection:=ds.Donor.all().orderBy("name")
	var $items : cs.ItemSelection:=ds.Item.all().orderBy("name")
	var $data : Object:={ddDonor: This.drop($donors.extract("name"); ""); ddWh: This.drop(This.warehouses.extract("name"); ""); ddItem: This.drop($items.extract("name"); ""); qty: 100; expiry: !00-00-00!}
	If (This.dialog("NewGift"; $data))
		var $result : Object:=cs.StockService.me.receiveInKind($donors[$data.ddDonor.index].ID; This.warehouses[$data.ddWh.index].ID; $items[$data.ddItem.index].ID; $data.qty; $data.expiry; This.today(); This.actor())
		If ($result.success)
			This.lotID:=$result.lotID
		End if
		This.loadStock()
		This.say("stockMessage"; $result; "Received as "+String($result.lotNo)+" ("+String($result.donation)+").")
	End if

Function dialog($form : Text; $data : Object) : Boolean
	var $window : Integer:=Open form window($form; Movable form dialog box; Horizontally centered; Vertically centered)
	DIALOG($form; $data)
	var $accepted : Boolean:=(OK=1)
	CLOSE WINDOW($window)
	return $accepted

// ---------------------------------------------------------------- 3 allocation
Function simWarehouseID() : Integer
	return This.warehouses[This.ddSimWh.index].ID

Function loadAllocation()
	var $policy : cs.PriorityPolicyEntity:=ds.PriorityPolicy.get(This.pickID(This.ddPolicy; This.policyIDs))
	This.policyText:=$policy.description+"  Weights: urgency "+cs.Fmt.me.num($policy.wUrgency; 2)+", vulnerability "+cs.Fmt.me.num($policy.wVulnerability; 2)+", waiting "+cs.Fmt.me.num($policy.wWaiting; 2)+", deadline "+cs.Fmt.me.num($policy.wDeadline; 2)+"."
	If (This.sim=Null) || (This.sim.warehouseID#This.simWarehouseID()) || (This.sim.policyID#$policy.ID)
		This.simulate()
	Else
		This.showSim()
	End if
	This.shortages:=cs.InsightService.me.shortages(This.simWarehouseID(); This.today())
	var $filter : Text:=This.choice(This.ddReqStatus)
	var $found : cs.AidRequestSelection:=($filter="Open requests") ? ds.AidRequest.query("status # :1 and status # :2"; "Fulfilled"; "Cancelled") : ds.AidRequest.query("status = :1"; $filter)
	var $rows : Collection:=[]
	var $r : cs.AidRequestEntity
	For each ($r; $found.orderBy("neededBy, ref"))
		$rows.push({id: $r.ID; ref: $r.ref; centre: $r.centre.name; kit: $r.kitType.name; kits: $r.kits; left: $r.outstanding; urgency: $r.urgency; due: cs.Fmt.me.date($r.neededBy); status: $r.status})
	End for each
	This.requests:=$rows
	This.requestItem:=$rows.query("id = :1"; Num(This.requestID)).first()
	This.reselect("lb_requests"; $rows; Num(This.requestID))

Function simulate()
	This.sim:=cs.AllocationService.me.simulate(This.simWarehouseID(); This.pickID(This.ddPolicy; This.policyIDs); This.today())
	This.allocMessage:=""
	This.showSim()

Function showSim()
	This.simRows:=This.sim.rows
	This.simSummary:=String(This.sim.allocated)+" of "+String(This.sim.wanted)+" kits can be supplied ("+cs.Fmt.me.pct(This.sim.allocated; This.sim.wanted)+")"
	This.coveragePic:=cs.Svg.me.coverage(This.sim.rows; 352; This.tokens())
	OBJECT SET ENABLED(*; "btn_commit"; This.sim.allocated>0)

Function commit()
	CONFIRM("Reserve "+String(This.sim.allocated)+" kits from "+This.sim.warehouse+" under "+This.sim.policy+"?"; "Commit"; "Cancel")
	If (OK=1)
		This.doCommit()
	End if

Function doCommit()
	var $result : Object:=cs.AllocationService.me.commit(This.sim; This.actor())
	This.sim:=Null
	This.loadAllocation()
	This.say("allocMessage"; $result; "Committed as "+String($result.ref)+": "+String($result.kits)+" kits reserved. Consolidate them on the Shipments page.")
	If ($result.success)
		This.lastRunID:=$result.runID
	End if

Function decisionPDF($preview : Boolean)
	var $run : cs.AllocationRunEntity:=ds.AllocationRun.all().orderBy("ID desc").first()
	If ($run=Null)
		This.allocMessage:="No allocation has been committed yet."
		return
	End if
	This.document("Decision"; $run.ID; $preview; "allocMessage")

Function requestDialog()
	var $centres : cs.CentreSelection:=ds.Centre.all().orderBy("name")
	var $kits : cs.KitTypeSelection:=ds.KitType.all().orderBy("name")
	var $data : Object:={ddCentre: This.drop($centres.extract("name"); ""); ddKit: This.drop($kits.extract("name"); ""); kits: 20; urgency: 3; needed: This.today()+7}
	If (This.dialog("NewRequest"; $data))
		var $result : Object:=cs.AllocationService.me.newRequest($centres[$data.ddCentre.index].ID; $kits[$data.ddKit.index].ID; $data.kits; $data.urgency; $data.needed; This.today(); This.actor())
		If ($result.success)
			This.requestID:=$result.requestID
			This.ddReqStatus:=This.drop(This.ddReqStatus.values; "Submitted")
		End if
		This.loadAllocation()
		This.say("allocMessage"; $result; String($result.ref)+" submitted. It needs approval before it can be allocated.")
	End if

Function requestAction($action : Text)
	If (This.requestItem=Null)
		This.allocMessage:="Select a request first."
		return
	End if
	var $result : Object
	If ($action="approve")
		$result:=cs.AllocationService.me.approve(This.requestItem.id; This.today(); This.actor())
	Else
		CONFIRM("Cancel request "+This.requestItem.ref+"?"; "Cancel request"; "Keep")
		If (OK=0)
			return
		End if
		$result:=cs.AllocationService.me.cancel(This.requestItem.id; This.today(); This.actor())
	End if
	This.sim:=Null
	This.loadAllocation()
	This.say("allocMessage"; $result; "Done.")

// Orders the missing quantities from one supplier against the gift with the most left to spend.
Function orderGap()
	var $lines : Collection:=This.shortages.query("gap > 0").map(Formula({itemID: $1.value.itemID; qty: $1.value.gap}))
	If ($lines.length=0)
		This.allocMessage:="Free stock covers the open demand of this warehouse."
		return
	End if
	var $best : cs.DonationEntity:=Null
	var $left : Real:=0
	var $d : cs.DonationEntity
	For each ($d; ds.Donation.query("kind = :1"; "Cash"))
		var $u : Real:=cs.StockService.me.uncommitted($d)
		If ($u>$left)
			$left:=$u
			$best:=$d
		End if
	End for each
	If ($best=Null)
		This.allocMessage:="No cash gift has money left to pay for an order."
		return
	End if
	var $supplier : cs.SupplierEntity:=ds.Supplier.all().orderBy("leadDays").first()
	CONFIRM("Order "+String($lines.length)+" missing items from "+$supplier.name+", paid from "+$best.ref+" ("+$best.donor.name+")?"; "Order"; "Cancel")
	If (OK=1)
		var $result : Object:=cs.StockService.me.order($supplier.ID; $best.ID; This.simWarehouseID(); $lines; This.today(); This.actor())
		This.say("allocMessage"; $result; String($result.ref)+" ordered ("+cs.Fmt.me.usd(Num($result.cost))+"). Receive it on the Warehouses page.")
	End if

// ---------------------------------------------------------------- 4 shipments
Function openShipment($id : Integer)
	This.shipmentID:=$id
	var $s : cs.ShipmentEntity:=ds.Shipment.get($id)
	This.ddShStatus:=This.drop(This.ddShStatus.values; (($s.status="Delivered") || ($s.status="Cancelled")) ? $s.status : "Open shipments")
	This.go(4)

Function loadShipments()
	var $filter : Text:=This.choice(This.ddShStatus)
	var $found : cs.ShipmentSelection
	Case of
		: ($filter="All shipments")
			$found:=ds.Shipment.all()
		: ($filter="Open shipments")
			$found:=ds.Shipment.query("status = :1 or status = :2 or status = :3"; "Planned"; "Loading"; "InTransit")
		Else
			$found:=ds.Shipment.query("status = :1"; $filter)
	End case
	var $rows : Collection:=[]
	var $s : cs.ShipmentEntity
	For each ($s; $found.orderBy("ID desc"))
		$rows.push({id: $s.ID; ref: $s.ref; status: $s.status; store: $s.warehouse.city; truck: $s.truck.plate; stops: $s.lines.request.centre.extract("name").distinct().join(", ")})
	End for each
	This.shipments:=$rows
	var $names : Collection:=This.warehouses.extract("name")
	This.ddLoadWh:=This.drop($names; This.choice(This.ddLoadWh))
	If (This.shipmentID=0) || (ds.Shipment.get(This.shipmentID)=Null)
		This.shipmentID:=($rows.length>0) ? $rows[0].id : 0
	End if
	This.loadShipment()
	This.reselect("lb_ships"; $rows; This.shipmentID)

Function loadShipment()
	var $s : cs.ShipmentEntity:=ds.Shipment.get(This.shipmentID)
	OBJECT SET VISIBLE(*; "pic_ship"; $s#Null)
	OBJECT SET ENABLED(*; "btn_advance"; False)
	OBJECT SET ENABLED(*; "btn_shcancel"; False)
	OBJECT SET ENABLED(*; "btn_waybill@"; $s#Null)
	OBJECT SET ENABLED(*; "btn_assign"; $s#Null)
	If ($s=Null)
		This.shTitle:="No shipment in this view"
		This.shSub:="Commit an allocation, then consolidate it into truck loads."
		This.shLines:=[]
		This.shRisk:=""
		return
	End if
	$s.reload()
	var $load : Object:=cs.LogisticsService.me.load($s)
	This.shTitle:=$s.ref+"  ·  "+$s.warehouse.name
	This.shSub:="Truck "+$s.truck.plate+" ("+$s.truck.name+") · "+cs.Fmt.me.int($load.kg)+" kg · "+String($load.m3)+" m³ · created "+cs.Fmt.me.date($s.createdOn)+(($s.departedOn=!00-00-00!) ? "" : (" · departed "+cs.Fmt.me.date($s.departedOn)+" · ETA "+cs.Fmt.me.date($s.etaOn)))+(($s.deliveredOn=!00-00-00!) ? "" : (" · delivered "+cs.Fmt.me.date($s.deliveredOn)))
	This.shPic:=cs.Svg.me.shipment($s.status; $load; 600; This.tokens())
	var $rows : Collection:=[]
	var $line : cs.ShipmentLineEntity
	For each ($line; $s.lines.orderBy("stopOrder"))
		$rows.push({id: $line.ID; stop: $line.stopOrder; centre: $line.request.centre.name; kit: $line.request.kitType.name; planned: $line.kitsPlanned; received: ($s.status="Delivered") ? String($line.kitsReceived) : "—"; reason: $line.shortReason})
	End for each
	This.shLines:=$rows
	var $crew : Collection:=[]
	var $a : cs.AssignmentEntity
	For each ($a; $s.crew)
		$crew.push($a.volunteer.name+" ("+$a.role+")")
	End for each
	var $risk : Text:=cs.LogisticsService.me.risk($s; This.today())
	This.shRisk:="Crew: "+(($crew.length=0) ? "nobody assigned" : $crew.join(", "))+(($risk="") ? "" : ("\n⚠︎ "+$risk))
	var $next : Text:=cs.LogisticsService.me.nextStatus($s.status)
	var $labels : Object:={Loading: "Start loading"; InTransit: "Dispatch truck"; Delivered: "Confirm delivery…"}
	OBJECT SET TITLE(*; "btn_advance"; ($next="") ? "Lifecycle complete" : String($labels[$next]))
	OBJECT SET ENABLED(*; "btn_advance"; $next#"")
	OBJECT SET ENABLED(*; "btn_shcancel"; ($s.status="Planned") || ($s.status="Loading"))
	var $free : Collection:=[]
	This.volunteerIDs:=[]
	var $v : cs.VolunteerEntity
	For each ($v; ds.Volunteer.query("available = :1"; True).orderBy("name"))
		If ($v.assignments.query("shipment.status = :1 or shipment.status = :2 or shipment.status = :3"; "Planned"; "Loading"; "InTransit").length=0)
			$free.push($v.name+" · "+$v.skills)
			This.volunteerIDs.push($v.ID)
		End if
	End for each
	This.ddVolunteer:=This.drop(($free.length=0) ? ["No free volunteer"] : $free; "")

Function advanceShipment()
	var $s : cs.ShipmentEntity:=ds.Shipment.get(This.shipmentID)
	If ($s=Null)
		return
	End if
	var $next : Text:=cs.LogisticsService.me.nextStatus($s.status)
	var $receipts : Collection:=Null
	If ($next="Delivered")
		var $lines : Collection:=This.shLines.map(Formula({id: $1.value.id; centre: $1.value.centre; kit: $1.value.kit; planned: $1.value.planned; got: $1.value.planned; reason: ""}))
		var $data : Object:={title: "Delivery of "+$s.ref; lines: $lines}
		If (Not(This.dialog("Receive"; $data)))
			return
		End if
		$receipts:=$data.lines.map(Formula({lineID: $1.value.id; received: Num($1.value.got); reason: $1.value.reason}))
	End if
	This.moveShipment($next; $receipts)

Function moveShipment($next : Text; $receipts : Collection)
	var $day : Date:=This.today()
	var $result : Object:=cs.LogisticsService.me.advance(This.shipmentID; $next; $receipts; $day; This.actor())
	If ($result.success) && (($next="Delivered") || ($next="Cancelled"))
		This.ddShStatus:=This.drop(This.ddShStatus.values; $next)
	End if
	This.loadShipments()
	This.say("shMessage"; $result; "Now "+$next+".")

Function consolidate()
	var $result : Object:=cs.LogisticsService.me.consolidate(This.warehouses[This.ddLoadWh.index].ID; This.today(); This.actor())
	If ($result.success)
		This.shipmentID:=ds.Shipment.query("ref = :1"; $result.shipments[0]).first().ID
		This.ddShStatus:=This.drop(This.ddShStatus.values; "Open shipments")
	End if
	This.loadShipments()
	This.say("shMessage"; $result; "Built "+String($result.shipments.length)+" truck load(s)"+((Num($result.unloaded)>0) ? (", "+String($result.unloaded)+" kits wait for a free truck.") : "."))

// ---------------------------------------------------------------- 5 distribution
Function loadDistribution()
	var $rows : Collection:=[]
	var $c : cs.CentreEntity
	For each ($c; ds.Centre.all().orderBy("name"))
		var $open : Integer:=0
		var $r : cs.AidRequestEntity
		For each ($r; $c.requests.query("status # :1 and status # :2"; "Fulfilled"; "Cancelled"))
			$open+=$r.kits-$r.received
		End for each
		$rows.push({id: $c.ID; name: $c.name; access: $c.access; open: $open})
	End for each
	This.centres:=$rows
	If (ds.Centre.get(This.centreID)=Null)
		This.centreID:=ds.Centre.query("code = :1"; "DON").first().ID
	End if
	This.loadCentre()
	This.reselect("lb_centres"; $rows; This.centreID)

Function loadCentre()
	var $c : cs.CentreEntity:=ds.Centre.get(This.centreID)
	var $rain : cs.ForecastSelection:=$c.forecasts.query("day >= :1"; This.today()).orderBy("day")
	This.cTitle:=$c.name
	This.cFacts:=$c.district+", "+$c.province+" · "+cs.Fmt.me.int($c.households.length)+" households registered · access "+$c.access+(($c.accessNote="") ? "" : (" — "+$c.accessNote))+(($rain.length=0) ? "" : ("\nOpen-Meteo: "+cs.Fmt.me.num($rain.slice(0; 3).sum("rainMm"); 0)+" mm rain in 3 days, up to "+cs.Fmt.me.num($rain.slice(0; 3).max("tempMax"); 0)+" °C"))
	This.recon:=cs.DistributionService.me.reconcile($c.ID)
	var $kits : Collection:=This.recon.extract("kit")
	This.kitIDs:=This.recon.extract("kitTypeID")
	var $previous : Text:=This.choice(This.ddDistKit)
	If ($previous="") || ($kits.indexOf($previous)<0)
		var $stocked : Collection:=This.recon.query("stock > 0")
		$previous:=($stocked.length>0) ? $stocked[0].kit : ""
	End if
	This.ddDistKit:=This.drop(($kits.length=0) ? ["Nothing delivered yet"] : $kits; $previous)
	This.loadQueue()

Function loadQueue()
	var $kit : Integer:=This.pickID(This.ddDistKit; This.kitIDs)
	This.queue:=($kit=0) ? [] : cs.DistributionService.me.queue(This.centreID; $kit; This.today())
	This.picked:=[]
	var $stock : Object:=This.recon.query("kitTypeID = :1"; $kit).first()
	This.stockLeft:=($stock=Null) ? 0 : $stock.stock
	This.queueTitle:="Households waiting, most vulnerable first — "+String(This.stockLeft)+" kits in stock"
	LISTBOX SELECT ROW(*; "lb_queue"; 0; lk remove from selection)

Function selectTop()
	var $n : Integer:=(This.stockLeft<This.queue.length) ? This.stockLeft : This.queue.length
	LISTBOX SELECT ROW(*; "lb_queue"; 0; lk remove from selection)
	var $i : Integer
	For ($i; 1; $n)
		LISTBOX SELECT ROW(*; "lb_queue"; $i; lk add to selection)
	End for
	This.picked:=This.queue.slice(0; $n)
	This.distMessage:=String($n)+" households selected."

Function distribute()
	var $ids : Collection:=(This.picked=Null) ? [] : This.picked.extract("householdID")
	var $result : Object:=cs.DistributionService.me.record(This.centreID; This.pickID(This.ddDistKit; This.kitIDs); $ids; This.today(); This.actor())
	This.loadDistribution()
	This.say("distMessage"; $result; "Recorded "+String($result.ref)+" for "+String($result.households)+" households.")

Function reportLoss()
	var $text : Text:=Request("Kits lost or damaged, then the reason (for example: 2 rain damage)"; ""; "Record"; "Cancel")
	If (OK=1)
		var $kits : Integer:=Num($text)
		var $space : Integer:=Position(" "; $text)
		var $result : Object:=cs.DistributionService.me.loss(This.centreID; This.pickID(This.ddDistKit; This.kitIDs); $kits; ($space=0) ? "" : Substring($text; $space+1); This.today(); This.actor())
		This.loadDistribution()
		This.say("distMessage"; $result; "Loss recorded.")
	End if

Function centreDialog()
	var $data : Object:={name: ""; district: ""; province: ""; population: 2000; lat: 0; lon: 0; found: "Type a town, then find it on OpenStreetMap."}
	If (This.dialog("NewCentre"; $data))
		var $result : Object:=This.addCentre($data)
		This.loadDistribution()
		This.say("distMessage"; $result; "Centre registered.")
	End if

Function addCentre($data : Object) : Object
	If ($data.name="") || (($data.lat=0) && ($data.lon=0))
		return {success: False; message: "A centre needs a name and a position."}
	End if
	var $code : Text:="C"+cs.Fmt.me.pad(ds.Centre.all().length+1; 2)
	var $values : Object:={code: $code; name: $data.name; district: $data.district; province: $data.province; lat: $data.lat; lon: $data.lon; population: $data.population; access: "Open"; accessNote: ""}
	var $me : cs.Shell:=This
	return cs.Db.me.atomic(Formula($me._addCentre($values)))

// Returns a plain object: atomic() adds its outcome to it.
Function _addCentre($values : Object) : Object
	return {centreID: cs.Db.me.make(ds.Centre; $values).ID}

// ---------------------------------------------------------------- 6 donors
Function loadDonors()
	var $rows : Collection:=[]
	var $d : cs.DonorEntity
	For each ($d; ds.Donor.all())
		$rows.push({id: $d.ID; name: $d.name; type: $d.donorType; given: $d.donations.sum("amountUSD"); givenText: cs.Fmt.me.usd($d.donations.sum("amountUSD"))})
	End for each
	This.donors:=$rows.orderBy("given desc")
	If (ds.Donor.get(This.donorID)=Null)
		This.donorID:=This.donors[0].id
	End if
	This.loadDonor()
	This.reselect("lb_donors"; This.donors; This.donorID)

Function loadDonor()
	var $f : cs.Fmt:=cs.Fmt.me
	var $i : Object:=cs.ImpactService.me.donor(This.donorID)
	This.dnTitle:=$i.donor
	This.dnTile1:=$f.usd($i.given)
	This.dnTile2:=$f.int($i.households)
	This.dnTile3:=$f.int($i.people)
	This.dnTile4:=$f.int($i.kits)
	This.dnFacts:="Committed to orders "+$f.usd($i.committed)+" · received "+$f.usd($i.received)+" · dispatched "+$f.usd($i.dispatched)+" · written off "+$f.usd($i.writtenOff)+" · in stock "+$f.usd($i.onHand)
	This.donorPic:=cs.Svg.me.render(cs.Svg.me.bars($i.centres.slice(0; 8); 640; This.tokens()))
	var $rows : Collection:=[]
	var $g : cs.DonationEntity
	For each ($g; ds.Donor.get(This.donorID).donations.orderBy("receivedOn desc"))
		$rows.push({ref: $g.ref; date: $f.date($g.receivedOn); kind: $g.kind; amount: $f.usd($g.amountUSD); note: $g.note+" · "+$g.sector})
	End for each
	This.gifts:=$rows

// ---------------------------------------------------------------- 7 search
Function criteria() : Object
	return {text: This.q; kind: This.choice(This.ddKind); status: (This.ddStatus.index=0) ? "" : This.choice(This.ddStatus); province: (This.ddProvince.index=0) ? "" : This.choice(This.ddProvince); urgency: (This.ddUrgency.index=0) ? 0 : (This.ddUrgency.index+1); from: (This.fromDate=!00-00-00!) ? "" : cs.Fmt.me.iso(This.fromDate); to: (This.toDate=!00-00-00!) ? "" : cs.Fmt.me.iso(This.toDate)}

Function search($remember : Boolean)
	This.results:=cs.SearchService.me.run(This.criteria())
	var $facets : Collection:=[]
	var $kind : Text
	For each ($kind; This.results.extract("kind").distinct())
		$facets.push(String(This.results.query("kind = :1"; $kind).length)+" "+Lowercase($kind)+"(s)")
	End for each
	This.resultCount:=(This.results.length=0) ? "Nothing matches. Widen the filters." : (String(This.results.length)+" records: "+$facets.join(", ")+" — double-click to open")
	If (This.results.query("kind = :1"; "Household").length=cs.SearchService.me.householdLimit)
		This.resultCount+=" (households limited to the first "+String(cs.SearchService.me.householdLimit)+")"
	End if
	If ($remember)
		cs.Prefs.me.remember("history"; This.q; 10)
	End if
	This.ddHistory:=This.drop(["—"].combine(This.prefs().history); "—")
	This.ddSaved:=This.drop(["—"].combine(This.prefs().savedSearches.extract("name")); "—")

Function applySearch($c : Object)
	This.q:=String($c.text)
	This.ddKind:=This.drop(This.ddKind.values; String($c.kind))
	This.ddStatus:=This.drop(This.ddStatus.values; String($c.status))
	This.ddProvince:=This.drop(This.ddProvince.values; String($c.province))
	This.ddUrgency:=This.drop(This.ddUrgency.values; This.ddUrgency.values[(Num($c.urgency)>1) ? (Num($c.urgency)-1) : 0])
	This.fromDate:=cs.Fmt.me.asDate($c.from)
	This.toDate:=cs.Fmt.me.asDate($c.to)
	This.search(False)

Function saveSearch()
	var $name : Text:=Request("Name this search:"; ""; "Save"; "Cancel")
	If (OK=1) && ($name#"")
		var $list : Collection:=This.prefs().savedSearches.filter(Formula($1.value.name#$2); $name)
		$list.push({name: $name; criteria: This.criteria()})
		cs.Prefs.me.set("savedSearches"; $list)
		This.search(False)
	End if

Function exportCSV()
	var $file : Text:=Select document(System folder(Desktop)+"reliefos-search.csv"; "csv"; "Export results"; File name entry)
	If (OK=1)
		File(Document; fk platform path).setText(cs.SearchService.me.csv(This.results))
		This.resultCount:="Exported "+String(This.results.length)+" rows."
	End if

// ---------------------------------------------------------------- 8 settings, feeds, documents
Function loadSettings()
	var $p : Object:=This.prefs()
	This.ddAppearance:=This.drop(["System"; "Light"; "Dark"]; $p.appearance)
	This.ddTheme:=This.drop(cs.Theme.me.names(); $p.theme)
	This.ddAccent:=This.drop(cs.Theme.me.accents(); $p.accent)
	This.ddDensity:=This.drop(["Comfortable"; "Compact"]; $p.density)
	This.ddLanding:=This.drop(This.titles(); This.titles()[$p.landingPage-1])
	This.showMap:=$p.showMap
	This.showBulletins:=$p.showBulletins
	This.operator:=$p.operator
	This.appname:=$p.appname
	var $rows : Collection:=[]
	var $pair : Collection
	For each ($pair; [["Open-Meteo weather"; "Forecast"]; ["OpenStreetMap road routes"; "RoadRoute"]; ["ReliefWeb bulletins"; "Bulletin"]])
		var $first : 4D.Entity:=ds[$pair[1]].all().first()
		$rows.push({name: $pair[0]; count: ds[$pair[1]].all().length; at: ($first=Null) ? "never" : Replace string(Substring($first.retrievedAt; 1; 16); "T"; " ")})
	End for each
	This.feeds:=$rows
	var $docs : Collection:=[]
	var $d : cs.IssuedDocEntity
	For each ($d; ds.IssuedDoc.all().orderBy("ID desc"))
		$docs.push({id: $d.ID; number: $d.number; type: $d.docType; version: $d.version; date: cs.Fmt.me.date($d.issuedOn); by: $d.actor})
	End for each
	This.documents:=$docs
	This.documentItem:=Null

Function setPref($name : Text)
	Case of
		: ($name="dd_pref0")
			cs.Prefs.me.set("appearance"; This.choice(This.ddAppearance))
		: ($name="dd_pref1")
			cs.Prefs.me.set("theme"; This.choice(This.ddTheme))
		: ($name="dd_pref2")
			cs.Prefs.me.set("accent"; This.choice(This.ddAccent))
		: ($name="dd_pref3")
			cs.Prefs.me.set("density"; This.choice(This.ddDensity))
		: ($name="dd_pref4")
			cs.Prefs.me.set("landingPage"; This.ddLanding.index+1)
		: ($name="cb_map")
			cs.Prefs.me.set("showMap"; This.showMap)
		: ($name="cb_news")
			cs.Prefs.me.set("showBulletins"; This.showBulletins)
		: ($name="in_operator")
			cs.Prefs.me.set("operator"; This.operator)
		: ($name="in_appname")
			cs.Prefs.me.set("appname"; This.appname)
	End case
	This.sim:=Null
	This.applyTheme()

Function refreshFeed($what : Text)
	This.feedMessage:="Contacting "+$what+"… you can keep working."
	OBJECT SET ENABLED(*; "btn_feed@"; False)
	CALL WORKER("reliefos_feeds"; "FEED_Refresh"; Current form window; $what; This.prefs().appname)

Function feedDone($what : Text; $result : Object)
	OBJECT SET ENABLED(*; "btn_feed@"; True)
	This.feedMessage:=$result.success ? ($what+": "+String($result.count)+" records stored. "+String($result.message)) : ($what+" failed: "+String($result.message)+" Cached data is kept.")
	If (This.page=8) || (This.page=1)
		This.refresh()
		This.applyTheme()
	End if

Function document($type : Text; $id : Integer; $preview : Boolean; $message : Text)
	var $issued : Object:=cs.DocumentService.me.issue($type; $id; This.today(); This.actor())
	If (Not($issued.success))
		This.say($message; $issued; "")
		return
	End if
	This.output($issued.documentID; $issued.number; $preview; $message)

Function output($documentID : Integer; $number : Text; $preview : Boolean; $message : Text)
	If ($preview)
		cs.DocumentService.me.preview($documentID)
		This[$message]:=$number+" previewed."
	Else
		var $path : Text:=Select document(System folder(Desktop)+$number+".pdf"; "pdf"; "Save PDF"; File name entry)
		If (OK=1)
			var $result : Object:=cs.DocumentService.me.toPDF($documentID; File(Document; fk platform path))
			This.say($message; $result; $number+" saved as PDF ("+String($result.pages)+" page(s)).")
		End if
	End if

Function resetDemo()
	CONFIRM("Remove every business record, including your own, and reload the synthetic operation?"; "Reset"; "Keep my data")
	If (OK=1)
		var $result : Object:=cs.Seeder.new(This.today()).reset()
		This.sim:=Null
		This.centreID:=0
		This.shipmentID:=0
		This.lotID:=0
		This.donorID:=0
		This.start()
		This.say("feedMessage"; $result; "Demonstration data reloaded.")
	End if

// ---------------------------------------------------------------- guided tour
Function steps() : Collection
	return [\
		{page: 1; title: "1 · The morning picture"; text: "A cyclone has flooded central Mozambique. The map shows stores, sites, roads and trucks. The exception centre ranks what needs a decision. Double-click any line to act on it."; action: "Open the worst case"}; \
		{page: 2; title: "2 · Stock you can trust"; text: "Every unit is in a ledger. One lot of purification tablets has expired. Writing it off empties it and keeps the history."; action: "Write off expired lot"}; \
		{page: 3; title: "3 · Allocate under shortage"; text: "There is not enough shelter and food stock at Beira. Compare policies: nothing is written while you simulate."; action: "Try fair share"}; \
		{page: 3; title: "4 · Commit the decision"; text: "Commit reserves whole kits from the soonest-expiring lots, in one transaction. The decision record keeps the scores and reasons."; action: "Commit allocation"}; \
		{page: 4; title: "5 · Consolidate trucks"; text: "Reservations are packed into trucks by weight and volume, nearby sites together. A request that does not fit is split."; action: "Build truck loads"}; \
		{page: 4; title: "6 · Dispatch and receive"; text: "Dispatch posts stock movements. On arrival, one kit is recorded damaged: the shortfall goes back into demand."; action: "Deliver with shortage"}; \
		{page: 5; title: "7 · Hand out, fully accounted"; text: "Serve the most vulnerable first. Try it twice: the same household cannot receive the same package within 30 days."; action: "Serve households"}; \
		{page: 6; title: "8 · Show donors the result"; text: "Each donation is traced to lots, trucks and households. Preview the impact report."; action: "Preview impact report"}]

Function tour($step : Integer)
	var $steps : Collection:=This.steps()
	This.tourStep:=($step>=$steps.length) ? -1 : $step
	var $on : Boolean:=(This.tourStep>=0)
	OBJECT SET VISIBLE(*; "btn_tour"; Not($on))
	OBJECT SET VISIBLE(*; "stx_tourtitle"; $on)
	OBJECT SET VISIBLE(*; "smu_tourtext"; $on)
	OBJECT SET VISIBLE(*; "btn_tourdo"; $on)
	OBJECT SET VISIBLE(*; "btn_tourback"; $on)
	OBJECT SET VISIBLE(*; "btn_tournext"; $on)
	OBJECT SET VISIBLE(*; "btn_tourend"; $on)
	If ($on)
		var $s : Object:=$steps[This.tourStep]
		This.tourTitle:=$s.title
		This.tourText:=$s.text
		OBJECT SET TITLE(*; "btn_tourdo"; $s.action)
		OBJECT SET TITLE(*; "btn_tournext"; (This.tourStep=($steps.length-1)) ? "Finish" : "Next")
		This.go($s.page)
	End if

Function tourAct()
	var $beira : Text:="Beira Central Warehouse"
	Case of
		: (This.tourStep=0)
			var $first : Object:=This.alerts.first()
			This.openRecord($first.page; $first.id)
		: (This.tourStep=1)
			var $lot : cs.LotEntity:=ds.Lot.query("expiresOn # :1 and expiresOn <= :2 and status # :3"; !00-00-00!; This.today(); "WrittenOff").first()
			If ($lot=Null)
				This.stockMessage:="The expired lot is already written off."
			Else
				This.lotID:=$lot.ID
				This.loadStock()
				var $result : Object:=cs.StockService.me.writeOff($lot.ID; "Expired"; This.today(); This.actor())
				This.loadStock()
				This.say("stockMessage"; $result; $lot.lotNo+" written off. The ledger keeps every unit.")
			End if
		: (This.tourStep=2)
			This.ddSimWh:=This.drop(This.ddSimWh.values; $beira)
			This.ddPolicy:=This.drop(This.ddPolicy.values; This.ddPolicy.values[This.ddPolicy.values.length-1])
			This.loadAllocation()
		: (This.tourStep=3)
			This.doCommit()
		: (This.tourStep=4)
			This.ddLoadWh:=This.drop(This.warehouses.extract("name"); $beira)
			This.consolidate()
		: (This.tourStep=5)
			This.tourDeliver()
		: (This.tourStep=6)
			This.selectTop()
			If (This.picked.length>3)
				This.picked:=This.picked.slice(0; 3)
			End if
			This.distribute()
		: (This.tourStep=7)
			var $donor : cs.DonorEntity:=ds.Donor.query("code = :1"; "MERIDIAN").first()
			This.donorID:=$donor.ID
			This.loadDonors()
			This.document("Impact"; $donor.ID; This.capture=Null; "donorMessage")
	End case

// Takes the newest planned load through loading, dispatch and a delivery with one damaged kit.
Function tourDeliver()
	var $s : cs.ShipmentEntity:=ds.Shipment.query("status = :1 and warehouse.code = :2"; "Planned"; "BEI").orderBy("ID desc").first()
	If ($s=Null)
		This.shMessage:="No planned load: run steps 4 and 5 first."
		return
	End if
	This.shipmentID:=$s.ID
	var $log : cs.LogisticsService:=cs.LogisticsService.me
	var $result : Object:=$log.advance($s.ID; "Loading"; Null; This.today(); This.actor())
	If ($result.success)
		$result:=$log.advance($s.ID; "InTransit"; Null; This.today(); This.actor())
	End if
	If ($result.success)
		var $line : cs.ShipmentLineEntity:=$s.lines.orderBy("stopOrder").first()
		$result:=$log.advance($s.ID; "Delivered"; [{lineID: $line.ID; received: $line.kitsPlanned-1; reason: "One kit damaged in transit"}]; This.today(); This.actor())
		This.centreID:=$line.request.centreID
	End if
	This.ddShStatus:=This.drop(This.ddShStatus.values; "All shipments")
	This.loadShipments()
	This.say("shMessage"; $result; $s.ref+" delivered; one kit short, returned to demand.")

// ---------------------------------------------------------------- dispatching
Function clicked($name : Text)
	Case of
		: ($name="nav_@")
			This.go(Num(Substring($name; 5)))
		: ($name="btn_tour")
			This.tour(0)
		: ($name="btn_tourdo")
			This.tourAct()
		: ($name="btn_tournext")
			This.tour(This.tourStep+1)
		: ($name="btn_tourback")
			This.tour((This.tourStep>0) ? (This.tourStep-1) : 0)
		: ($name="btn_tourend")
			This.tour(-1)
		: ($name="btn_global")
			This.applySearch({text: This.globalText; kind: "Everything"; status: ""})
			This.go(7)
		: ($name="pic_map")
			This.mapClick()
		: ($name="pic_pipe")
			This.pipeClick()
		: ($name="btn_receive")
			This.receiveOrder()
		: ($name="btn_gift")
			This.giftDialog()
		: ($name="btn_quarantine")
			This.holdLot("Quarantine")
		: ($name="btn_block")
			This.holdLot("Blocked")
		: ($name="btn_release")
			This.holdLot("Available")
		: ($name="btn_writeoff")
			This.writeOff()
		: ($name="btn_trace")
			This.document("Trace"; This.lotID; False; "stockMessage")
		: ($name="btn_simulate")
			This.simulate()
		: ($name="btn_commit")
			This.commit()
		: ($name="btn_decision")
			This.decisionPDF(False)
		: ($name="btn_decview")
			This.decisionPDF(True)
		: ($name="btn_ordergap")
			This.orderGap()
		: ($name="btn_newreq")
			This.requestDialog()
		: ($name="btn_approve")
			This.requestAction("approve")
		: ($name="btn_reqcancel")
			This.requestAction("cancel")
		: ($name="btn_consolidate")
			This.consolidate()
		: ($name="btn_advance")
			This.advanceShipment()
		: ($name="btn_shcancel")
			CONFIRM("Cancel this load and return its kits to reserved stock?"; "Cancel load"; "Keep")
			If (OK=1)
				This.moveShipment("Cancelled"; Null)
			End if
		: ($name="btn_assign")
			var $result : Object:=cs.LogisticsService.me.crew(This.pickID(This.ddVolunteer; This.volunteerIDs); This.shipmentID; "Driver"; This.today(); This.actor())
			This.loadShipment()
			This.say("shMessage"; $result; "Crew assigned.")
		: ($name="btn_waybill")
			This.document("Waybill"; This.shipmentID; False; "shMessage")
		: ($name="btn_waybillview")
			This.document("Waybill"; This.shipmentID; True; "shMessage")
		: ($name="btn_top")
			This.selectTop()
		: ($name="btn_distribute")
			This.distribute()
		: ($name="btn_loss")
			This.reportLoss()
		: ($name="btn_report")
			This.document("Accountability"; This.centreID; False; "distMessage")
		: ($name="btn_newcentre")
			This.centreDialog()
		: ($name="btn_impact")
			This.document("Impact"; This.donorID; False; "donorMessage")
		: ($name="btn_impactview")
			This.document("Impact"; This.donorID; True; "donorMessage")
		: ($name="btn_run")
			This.search(True)
		: ($name="btn_clear")
			This.applySearch({kind: "Everything"})
		: ($name="btn_save")
			This.saveSearch()
		: ($name="btn_export")
			This.exportCSV()
		: ($name="btn_feed_wx")
			This.refreshFeed("Open-Meteo")
		: ($name="btn_feed_osm")
			This.refreshFeed("OpenStreetMap routes")
		: ($name="btn_feed_rw")
			This.refreshFeed("ReliefWeb")
		: ($name="btn_reprint") || ($name="btn_repdf")
			If (This.documentItem=Null)
				This.feedMessage:="Select an issued document first."
			Else
				This.output(This.documentItem.id; This.documentItem.number; $name="btn_reprint"; "feedMessage")
			End if
		: ($name="btn_reset")
			This.resetDemo()
		: ($name="cb_@")
			This.setPref($name)
	End case

Function changed($name : Text)
	Case of
		: ($name="dd_pref@") || ($name="in_operator") || ($name="in_appname")
			This.setPref($name)
		: ($name="dd_wh") || ($name="dd_lotstatus")
			This.lotID:=0
			This.loadStock()
		: ($name="dd_simwh") || ($name="dd_policy")
			This.sim:=Null
			This.loadAllocation()
		: ($name="dd_reqstatus")
			This.loadAllocation()
		: ($name="dd_shstatus")
			This.shipmentID:=0
			This.loadShipments()
		: ($name="dd_distkit")
			This.loadQueue()
		: ($name="dd_saved")
			If (This.ddSaved.index>0)
				This.applySearch(This.prefs().savedSearches[This.ddSaved.index-1].criteria)
			End if
		: ($name="dd_history")
			If (This.ddHistory.index>0)
				This.q:=This.choice(This.ddHistory)
				This.search(False)
			End if
		: ($name="in_global")
			This.applySearch({text: This.globalText; kind: "Everything"; status: ""})
			This.go(7)
	End case

Function selected($name : Text)
	Case of
		: ($name="lb_lots") && (This.lotItem#Null)
			This.lotID:=This.lotItem.id
			This.loadLot()
		: ($name="lb_ships") && (This.shipmentItem#Null)
			This.shipmentID:=This.shipmentItem.id
			This.shMessage:=""
			This.loadShipment()
		: ($name="lb_centres") && (This.centreItem#Null)
			This.centreID:=This.centreItem.id
			This.distMessage:=""
			This.loadCentre()
		: ($name="lb_donors") && (This.donorItem#Null)
			This.donorID:=This.donorItem.id
			This.loadDonor()
		: ($name="lb_requests") && (This.requestItem#Null)
			This.requestID:=This.requestItem.id
		: ($name="lb_sim") && (This.simItem#Null)
			This.allocMessage:=This.simItem.ref+": "+This.simItem.why+" → score "+String(This.simItem.score)+". "+This.simItem.reason+"."
	End case

Function opened($name : Text)
	Case of
		: ($name="lb_alerts") && (This.alert#Null)
			This.openRecord(This.alert.page; This.alert.id)
		: ($name="lb_results") && (This.result#Null)
			This.openRecord(This.result.page; This.result.id)
		: ($name="lb_bulletins") && (This.bulletin#Null)
			OPEN URL(This.bulletin.link)
		: ($name="lb_sim") && (This.simItem#Null)
			This.openRecord(3; This.simItem.requestID)
	End case

// ---------------------------------------------------------------- evidence capture (DEV_Capture)
Function captureStep()
	SET TIMER(0)
	var $names : Collection:=["operations"; "warehouses"; "allocation"; "allocation-committed"; "shipments"; "delivery"; "distribution"; "donors"; "search"; "settings"; "operations-dark"; "allocation-dark"; "tour"]
	If (This.capture.step>=0)
		var $picture : Picture
		FORM SCREENSHOT($picture)
		WRITE PICTURE FILE(This.capture.folder.file($names[This.capture.step]+".png").platformPath; $picture; ".png")
	End if
	This.capture.step+=1
	Case of
		: (This.capture.step=0)
			This.go(1)
		: (This.capture.step=1)
			This.go(2)
		: (This.capture.step=2)
			This.ddSimWh:=This.drop(This.ddSimWh.values; "Beira Central Warehouse")
			This.go(3)
		: (This.capture.step=3)
			This.doCommit()
		: (This.capture.step=4)
			This.go(4)
			This.ddLoadWh:=This.drop(This.ddLoadWh.values; "Beira Central Warehouse")
			This.consolidate()
		: (This.capture.step=5)
			This.tourDeliver()
		: (This.capture.step=6)
			This.go(5)
			This.selectTop()
		: (This.capture.step=7)
			This.donorID:=ds.Donor.query("code = :1"; "MERIDIAN").first().ID
			This.go(6)
		: (This.capture.step=8)
			This.applySearch({text: "Búzi"; kind: "Everything"})
			This.go(7)
		: (This.capture.step=9)
			This.go(8)
		: (This.capture.step=10)
			cs.Prefs.me.set("appearance"; "Dark")
			This.sim:=Null
			This.centreID:=0
			This.go(1)
		: (This.capture.step=11)
			This.go(3)
		: (This.capture.step=12)
			cs.Prefs.me.set("appearance"; "Light")
			This.sim:=Null
			This.tour(0)
		Else
			CANCEL
			return
	End case
	// The settings step goes through the worker, so give the network time before its picture.
	If (This.capture.step=9)
		This.refreshFeed("Open-Meteo")
		SET TIMER(360)
	Else
		SET TIMER(70)
	End if
