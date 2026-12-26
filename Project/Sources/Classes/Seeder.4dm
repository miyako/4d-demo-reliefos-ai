// Deterministic synthetic operation. The same anchor date always produces the same records.
// History is built through the real services, so it obeys every business rule.
// Organisation, donors, households and events are fictional; place names are real.
property anchor : Date
property state : Integer
property ids : Object

Class constructor($anchor : Date)
	This.anchor:=$anchor
	This.state:=4711
	This.ids:={}

// Linear congruential generator, so the data does not depend on 4D's Random.
Function next($bound : Integer) : Integer
	This.state:=((This.state*75)+74)%65537
	return This.state%$bound

Function isEmpty() : Boolean
	return ds.Warehouse.all().length=0

Function run() : Object
	If (Not(This.isEmpty()))
		return {success: True; skipped: True}
	End if
	var $me : cs.Seeder:=This
	return cs.Db.me.atomic(Formula($me._seed()))

// Demonstration reset. Only the explicit, confirmed command in Settings calls this.
Function reset() : Object
	var $me : cs.Seeder:=This
	var $result : Object:=cs.Db.me.atomic(Formula($me._wipe()))
	return $result.success ? This.run() : $result

Function _wipe() : Object
	var $name : Text
	For each ($name; ["AuditEvent"; "IssuedDoc"; "Bulletin"; "Forecast"; "RoadRoute"; "CentreLoss"; "DistributionRecord"; "Distribution"; "Assignment"; "Volunteer"; "Allocation"; "ShipmentLine"; "Shipment"; "AllocationRun"; "AidRequest"; "PriorityPolicy"; "Household"; "Centre"; "Truck"; "StockMovement"; "Lot"; "PurchaseLine"; "PurchaseOrder"; "Donation"; "KitLine"; "KitType"; "Item"; "Warehouse"; "Supplier"; "Donor"; "Counter"])
		If (ds[$name].all().drop().length>0)
			throw(1010; "Records are locked in "+$name+"; reset cancelled.")
		End if
	End for each
	return {}

Function _ok($result : Object) : Object
	If (Not($result.success))
		throw(1020; "Seeding failed: "+String($result.message))
	End if
	return $result

Function _id($dataclass : Text; $key : Text; $values : Object) : Integer
	var $e : 4D.Entity:=cs.Db.me.make(ds[$dataclass]; $values)
	This.ids[$key]:=$e.ID
	return $e.ID

Function _seed() : Object
	This._reference()
	This._places()
	This._stock()
	This._history()
	This._today()
	return {requests: ds.AidRequest.all().length}

Function _reference()
	var $r : Collection
	For each ($r; [["NORFUND"; "Nordlys Foundation"; "Foundation"; "Norway"]; ["ATLAS"; "Atlas Mutual Staff Giving"; "Corporate"; "Netherlands"]; ["SHORE"; "Shoreline Rotary Network"; "Community"; "South Africa"]; ["MERIDIAN"; "Meridian Government Aid"; "Government"; "Canada"]; ["PUBLIC"; "Public appeal donors"; "Individuals"; "Various"]; ["KILIMA"; "Kilima Foods"; "Corporate"; "Tanzania"]])
		This._id("Donor"; $r[0]; {code: $r[0]; name: $r[1]; donorType: $r[2]; country: $r[3]})
	End for each
	For each ($r; [["SAVANNA"; "Savanna Humanitarian Supply"; "Kenya"; 9]; ["DURBAN"; "Durban Relief Textiles"; "South Africa"; 7]; ["MAPUTO"; "Maputo Foods Cooperative"; "Mozambique"; 4]; ["MEDLINE"; "Medline Logistics Africa"; "South Africa"; 12]])
		This._id("Supplier"; $r[0]; {code: $r[0]; name: $r[1]; country: $r[2]; leadDays: $r[3]})
	End for each
	For each ($r; [["BEI"; "Beira Central Warehouse"; "Beira"; -19.8437; 34.8389; 4200]; ["QLM"; "Quelimane Forward Store"; "Quelimane"; -17.8786; 36.8883; 1800]; ["NPL"; "Nampula Northern Hub"; "Nampula"; -15.1165; 39.2666; 2600]])
		This._id("Warehouse"; $r[0]; {code: $r[0]; name: $r[1]; city: $r[2]; lat: $r[3]; lon: $r[4]; capacityM3: $r[5]})
	End for each
	// sku, name, category, unit, kg, m3, US$, shelf life in days (0 = does not expire)
	For each ($r; [["TARP"; "Reinforced tarpaulin 4×6 m"; "Shelter"; "sheet"; 5.2; 0.02; 14; 0]; ["ROPE"; "Rope, 30 m"; "Shelter"; "roll"; 1.4; 0.004; 4; 0]; ["BLNK"; "Thermal blanket"; "Shelter"; "piece"; 1.2; 0.008; 6; 0]; ["KTCH"; "Family kitchen set"; "Shelter"; "set"; 4.8; 0.03; 22; 0]; ["JERR"; "Jerrycan 20 L"; "WASH"; "piece"; 0.9; 0.022; 4; 0]; ["BUCK"; "Bucket with lid"; "WASH"; "piece"; 0.8; 0.012; 3; 0]; ["SOAP"; "Laundry soap bar"; "WASH"; "bar"; 0.25; 0.0003; 0.6; 0]; ["PURI"; "Water purification tablets"; "WASH"; "strip"; 0.02; 0.0001; 0.4; 540]; ["NETS"; "Insecticide-treated net"; "Health"; "piece"; 0.6; 0.004; 5; 0]; ["ORS"; "Oral rehydration salts"; "Health"; "sachet"; 0.03; 0.0001; 0.15; 720]; ["FAID"; "Household first-aid pack"; "Health"; "pack"; 0.7; 0.003; 9; 365]; ["MAIZ"; "Maize flour, 5 kg"; "Food"; "bag"; 5; 0.007; 3.4; 180]; ["BEAN"; "Dry beans, 2 kg"; "Food"; "bag"; 2; 0.0026; 3.1; 270]; ["OIL"; "Vegetable oil, 1 L"; "Food"; "bottle"; 0.95; 0.0012; 2.1; 300]; ["SALT"; "Iodised salt, 1 kg"; "Food"; "bag"; 1; 0.0009; 0.5; 0]; ["PADS"; "Menstrual hygiene pack"; "Dignity"; "pack"; 0.3; 0.0015; 2.6; 0]])
		This._id("Item"; $r[0]; {sku: $r[0]; name: $r[1]; category: $r[2]; unit: $r[3]; weightKg: $r[4]; volumeM3: $r[5]; unitCost: $r[6]; shelfLifeDays: $r[7]})
	End for each
	var $kit : Collection
	For each ($kit; [["SHEL"; "Family shelter kit"; "Shelter"; "A dry place to sleep and cook"; [["TARP"; 2]; ["ROPE"; 1]; ["BLNK"; 3]; ["KTCH"; 1]]]; ["WASH"; "Safe water kit"; "WASH"; "Collect, treat and store water"; [["JERR"; 2]; ["BUCK"; 1]; ["SOAP"; 6]; ["PURI"; 30]; ["NETS"; 2]]]; ["FOOD"; "Two-week food ration"; "Food"; "Staple food for a household of five"; [["MAIZ"; 6]; ["BEAN"; 3]; ["OIL"; 2]; ["SALT"; 1]]]; ["HLTH"; "Household health kit"; "Health"; "Diarrhoea and wound care"; [["ORS"; 20]; ["FAID"; 1]; ["NETS"; 2]]]; ["DIGN"; "Dignity kit"; "Dignity"; "Hygiene for women and girls"; [["PADS"; 4]; ["SOAP"; 4]; ["BUCK"; 1]]]])
		var $kitID : Integer:=This._id("KitType"; $kit[0]; {code: $kit[0]; name: $kit[1]; sector: $kit[2]; purpose: $kit[3]})
		For each ($r; $kit[4])
			cs.Db.me.make(ds.KitLine; {kitTypeID: $kitID; itemID: This.ids[$r[0]]; qty: $r[1]})
		End for each
	End for each
	For each ($r; [["BALANCED"; 1; "Balanced"; 0.4; 0.3; 0.2; 0.1; False; 200; "First version, urgency-weighted."]; ["BALANCED"; 2; "Balanced"; 0.35; 0.3; 0.15; 0.2; False; 40; "Adds weight to deadlines after the first response wave."]; ["LIFESAVE"; 1; "Life-saving first"; 0.6; 0.25; 0.05; 0.1; False; 40; "Highest urgency and vulnerability take all they need."]; ["FAIR"; 1; "Fair share"; 0.25; 0.35; 0.2; 0.2; True; 40; "Spreads scarce kits in proportion to priority."]])
		This._id("PriorityPolicy"; $r[0]+String($r[1]); {code: $r[0]+"-"+String($r[1]); version: $r[1]; name: $r[2]; wUrgency: $r[3]; wVulnerability: $r[4]; wWaiting: $r[5]; wDeadline: $r[6]; fairShare: $r[7]; validFrom: This.anchor-$r[8]; description: $r[9]})
	End for each
	For each ($r; [["ADY-412-MC"; "Scania 6×6"; 14000; 42]; ["AEK-077-MP"; "MAN 4×4"; 9000; 30]; ["ABJ-930-SF"; "Mercedes Atego"; 8000; 32]; ["AFC-215-NP"; "Isuzu FTR"; 7000; 28]; ["ACM-508-ZB"; "Toyota Dyna"; 3500; 16]; ["AGH-361-MC"; "Hino 500"; 10000; 36]; ["ADP-844-NP"; "Mitsubishi Canter"; 4000; 18]; ["AEZ-190-SF"; "Iveco Trakker"; 12000; 38]; ["AHB-603-ZB"; "Volvo FMX"; 13000; 40]])
		cs.Db.me.make(ds.Truck; {plate: $r[0]; name: $r[1]; capacityKg: $r[2]; capacityM3: $r[3]})
	End for each
	For each ($r; [["Amélia Cossa"; "driver, mechanic"; "Beira"]; ["Bento Macuácua"; "loading, forklift"; "Beira"]; ["Carla Nhantumbo"; "registration, Sena"; "Beira"]; ["Domingos Sitoe"; "driver"; "Quelimane"]; ["Ester Mondlane"; "nurse"; "Quelimane"]; ["Félix Chissano"; "registration, Lomwe"; "Quelimane"]; ["Graça Tembe"; "distribution lead"; "Nampula"]; ["Hélder Uamusse"; "driver, radio"; "Nampula"]; ["Inês Matsinhe"; "protection"; "Beira"]; ["Jorge Bila"; "logistics"; "Nampula"]; ["Kátia Ribeiro"; "distribution lead"; "Beira"]; ["Lucas Zandamela"; "loading"; "Quelimane"]])
		var $code : Text:="VOL-"+String(ds.Volunteer.all().length+1; "000")
		cs.Db.me.make(ds.Volunteer; {code: $code; name: $r[0]; skills: $r[1]; base: $r[2]; available: (ds.Volunteer.all().length#8)})
	End for each

Function _places()
	// code, name, district, province, lat, lon, population, access, note
	var $r : Collection
	var $h : Integer:=0
	For each ($r; [["DON"; "Dondo Secondary School"; "Dondo"; "Sofala"; -19.6094; 34.7431; 8400; "Open"; ""]; ["NHM"; "Nhamatanda Transit Camp"; "Nhamatanda"; "Sofala"; -19.2708; 34.2083; 6100; "Open"; ""]; ["BUZ"; "Búzi Riverside Site"; "Búzi"; "Sofala"; -19.8833; 34.6000; 9700; "Cut"; "Bridge approach under water; boat access only"]; ["CHM"; "Chimoio Municipal Ground"; "Chimoio"; "Manica"; -19.1164; 33.4833; 4300; "Open"; ""]; ["GOR"; "Gorongosa Mission"; "Gorongosa"; "Sofala"; -18.6833; 34.0667; 3600; "Open"; ""]; ["CAI"; "Caia River Camp"; "Caia"; "Sofala"; -17.8333; 35.3333; 5200; "Open"; ""]; ["NIC"; "Nicoadala Centre"; "Nicoadala"; "Zambézia"; -17.6100; 36.8200; 7800; "Open"; ""]; ["MOC"; "Mocuba Stadium"; "Mocuba"; "Zambézia"; -16.8392; 36.9856; 6900; "Open"; ""]; ["NMC"; "Namacurra School"; "Namacurra"; "Zambézia"; -17.4900; 37.0200; 8800; "Limited"; "Single lane over the Licungo diversion, daylight only"]; ["ANG"; "Angoche Harbour Site"; "Angoche"; "Nampula"; -16.2325; 39.9086; 7300; "Open"; ""]; ["MON"; "Monapo Market Site"; "Monapo"; "Nampula"; -14.9100; 40.3000; 3900; "Open"; ""]; ["RIB"; "Ribaué Health Post"; "Ribaué"; "Nampula"; -14.9600; 38.2700; 3100; "Open"; ""]])
		var $id : Integer:=This._id("Centre"; $r[0]; {code: $r[0]; name: $r[1]; district: $r[2]; province: $r[3]; lat: $r[4]; lon: $r[5]; population: $r[6]; access: $r[7]; accessNote: $r[8]})
		var $i : Integer
		For ($i; 1; 42)
			$h+=1
			cs.Db.me.make(ds.Household; {code: "HH-"+String($h; "00000"); centreID: $id; members: 2+This.next(7); under5: This.next(3); elderly: (This.next(5)=0) ? 1 : 0; pregnant: This.next(11)=0; disabled: This.next(13)=0; registeredOn: This.anchor-35+This.next(5); active: True})
		End for
	End for each

// Demand script: centre, kit, kits, urgency, requested (days ago), needed (days from anchor)
Function _demand($wave : Integer) : Collection
	Case of
		: ($wave=1)
			return [["DON"; "SHEL"; 24; 5; 31; -24]; ["DON"; "FOOD"; 30; 5; 31; -24]; ["NHM"; "WASH"; 26; 4; 31; -23]; ["CHM"; "FOOD"; 18; 3; 30; -20]; ["NIC"; "SHEL"; 22; 5; 31; -23]; ["NIC"; "WASH"; 28; 5; 30; -23]; ["MOC"; "FOOD"; 24; 4; 30; -22]; ["ANG"; "SHEL"; 20; 4; 30; -21]; ["MON"; "HLTH"; 16; 3; 29; -20]]
		: ($wave=2)
			return [["DON"; "WASH"; 28; 4; 20; -10]; ["NHM"; "FOOD"; 32; 5; 20; -11]; ["GOR"; "SHEL"; 18; 3; 19; -9]; ["CAI"; "FOOD"; 26; 4; 19; -10]; ["NMC"; "FOOD"; 30; 5; 19; -11]; ["MOC"; "SHEL"; 20; 4; 19; -9]; ["ANG"; "WASH"; 24; 4; 18; -8]; ["RIB"; "HLTH"; 14; 3; 18; -7]; ["CHM"; "DIGN"; 18; 2; 18; -5]]
		: ($wave=3)
			return [["NHM"; "SHEL"; 22; 4; 10; 1]; ["CAI"; "WASH"; 24; 5; 10; -1]; ["NIC"; "FOOD"; 30; 4; 9; 0]; ["NMC"; "HLTH"; 20; 5; 9; -2]; ["MON"; "FOOD"; 18; 3; 9; 3]; ["DON"; "DIGN"; 20; 3; 9; 4]]
		: ($wave=4)
			return [["GOR"; "FOOD"; 24; 4; 4; 4]; ["CHM"; "WASH"; 16; 3; 4; 6]; ["MOC"; "HLTH"; 20; 4; 4; 3]; ["NIC"; "DIGN"; 22; 3; 4; 7]; ["ANG"; "FOOD"; 28; 5; 3; 2]; ["RIB"; "SHEL"; 12; 3; 3; 8]]
		Else
			// Open demand, more than the shelter and food stock can cover.
			return [["DON"; "SHEL"; 40; 4; 3; 6]; ["NHM"; "HLTH"; 24; 3; 8; -1]; ["CAI"; "SHEL"; 36; 5; 6; 2]; ["GOR"; "WASH"; 20; 3; 2; 9]; ["BUZ"; "FOOD"; 45; 5; 5; 1]; ["BUZ"; "WASH"; 40; 5; 5; 1]; ["NMC"; "SHEL"; 34; 5; 12; -3]; ["NIC"; "HLTH"; 26; 4; 3; 5]; ["MOC"; "WASH"; 30; 4; 2; 6]; ["ANG"; "DIGN"; 22; 2; 6; 9]; ["MON"; "SHEL"; 18; 3; 2; 10]; ["NHM"; "DIGN"; 20; 2; 1; 12]; ["CHM"; "SHEL"; 16; 2; 1; 11]]
	End case

// Buys exactly what the script needs, with a deliberately thin margin on scarce items.
Function _stock()
	var $need : Object:={}
	var $wave : Integer
	var $row : Collection
	For ($wave; 1; 5)
		For each ($row; This._demand($wave))
			var $centre : cs.CentreEntity:=ds.Centre.get(This.ids[$row[0]])
			var $w : Text:=cs.LogisticsService.me.nearestWarehouse($centre).code
			$need[$w]:=$need[$w] || {history: {}; open: {}}
			var $bucket : Text:=($wave<5) ? "history" : "open"
			var $kl : cs.KitLineEntity
			For each ($kl; ds.KitType.get(This.ids[$row[1]]).lines)
				$need[$w][$bucket][$kl.item.sku]:=Num($need[$w][$bucket][$kl.item.sku])+($kl.qty*$row[2])
			End for each
		End for each
	End for
	var $cover : Object:={TARP: 0.45; BLNK: 0.55; KTCH: 0.7; MAIZ: 0.6; ORS: 0.85}
	var $supplierOf : Object:={Shelter: "DURBAN"; WASH: "SAVANNA"; Health: "MEDLINE"; Food: "MAPUTO"; Dignity: "SAVANNA"}
	var $cash : Object:={}
	var $c : Collection
	For each ($c; [["NORFUND"; 180000; "Unrestricted"]; ["MERIDIAN"; 240000; "Shelter and WASH"]; ["PUBLIC"; 96000; "Unrestricted"]; ["ATLAS"; 38000; "Food"]; ["SHORE"; 21000; "Health"]])
		$cash[$c[0]]:=This._id("Donation"; "cash"+$c[0]; {ref: cs.Db.me.nextRef("DN"); donorID: This.ids[$c[0]]; kind: "Cash"; receivedOn: This.anchor-58+This.next(6); amountUSD: $c[1]; sector: $c[2]; note: "Emergency appeal pledge"})
	End for each
	var $funder : Object:={Shelter: "MERIDIAN"; WASH: "MERIDIAN"; Health: "SHORE"; Food: "ATLAS"; Dignity: "PUBLIC"}
	var $w2 : Text
	For each ($w2; ["BEI"; "QLM"; "NPL"])
		var $orders : Object:={}
		var $item : cs.ItemEntity
		For each ($item; ds.Item.all().orderBy("sku"))
			var $history : Integer:=Num($need[$w2].history[$item.sku])
			var $open : Integer:=Num($need[$w2].open[$item.sku])
			var $qty : Integer:=$history+Int($open*(($cover[$item.sku]=Null) ? 1.4 : $cover[$item.sku]))+10
			$orders[$item.category]:=$orders[$item.category] || []
			$orders[$item.category].push({itemID: $item.ID; qty: $qty})
		End for each
		var $category : Text
		For each ($category; $orders)
			var $po : Object:=This._ok(cs.StockService.me.order(This.ids[$supplierOf[$category]]; $cash[$funder[$category]]; This.ids[$w2]; $orders[$category]; This.anchor-50; "K. Ribeiro"))
			This._ok(cs.StockService.me.receiveOrder($po.orderID; This.anchor-40+This.next(5); "B. Macuácua"))
		End for each
	End for each
	// An order still on the way, and in-kind gifts with short shelf lives.
	This._ok(cs.StockService.me.order(This.ids.DURBAN; $cash.NORFUND; This.ids.BEI; [{itemID: This.ids.TARP; qty: 160}; {itemID: This.ids.BLNK; qty: 200}]; This.anchor-5; "K. Ribeiro"))
	This._ok(cs.StockService.me.receiveInKind(This.ids.KILIMA; This.ids.BEI; This.ids.OIL; 120; This.anchor+38; This.anchor-12; "B. Macuácua"))
	This._ok(cs.StockService.me.receiveInKind(This.ids.KILIMA; This.ids.QLM; This.ids.BEAN; 90; This.anchor+29; This.anchor-12; "L. Zandamela"))

Function _history()
	var $wave : Integer
	// wave → allocated, dispatched, delivered, distributed (days ago)
	var $when : Collection:=[Null; [29; 28; 26; 25]; [17; 16; 14; 13]; [8; 7; 5; 4]]
	For ($wave; 1; 3)
		var $t : Collection:=$when[$wave]
		var $requestIDs : Collection:=This._request($wave)
		This._allocate($t[0])
		var $code : Text
		For each ($code; ["BEI"; "QLM"; "NPL"])
			var $load : Object:=This._ok(cs.LogisticsService.me.consolidate(This.ids[$code]; This.anchor-$t[0]; "J. Bila"))
			var $ref : Text
			For each ($ref; $load.shipments)
				var $s : cs.ShipmentEntity:=ds.Shipment.query("ref = :1"; $ref).first()
				This._ok(cs.LogisticsService.me.advance($s.ID; "Loading"; Null; This.anchor-$t[1]; "B. Macuácua"))
				This._ok(cs.LogisticsService.me.advance($s.ID; "InTransit"; Null; This.anchor-$t[1]; "J. Bila"))
				var $receipts : Collection:=[]
				var $line : cs.ShipmentLineEntity
				For each ($line; $s.lines.orderBy("stopOrder"))
					If (($wave=2) && ($line.request.centre.code="NMC"))
						$receipts.push({lineID: $line.ID; received: $line.kitsPlanned-3; reason: "Water damage at the Licungo crossing"})
					End if
				End for each
				This._ok(cs.LogisticsService.me.advance($s.ID; "Delivered"; $receipts; This.anchor-$t[2]; "G. Tembe"))
			End for each
		End for each
		// Distribute most of what arrived; some stays in stock at the centre.
		var $r : cs.AidRequestEntity
		For each ($r; ds.AidRequest.query("ID in :1"; $requestIDs).orderBy("ID"))
			var $queue : Collection:=cs.DistributionService.me.queue($r.centreID; $r.kitTypeID; This.anchor-$t[3])
			var $n : Integer:=Int($r.received*(($wave=3) ? 0.55 : 0.9))
			$n:=($n>$queue.length) ? $queue.length : $n
			If ($n>0)
				This._ok(cs.DistributionService.me.record($r.centreID; $r.kitTypeID; $queue.slice(0; $n).extract("householdID"); This.anchor-$t[3]; "G. Tembe"))
			End if
		End for each
	End for
	This._ok(cs.DistributionService.me.loss(This.ids.DON; This.ids.FOOD; 1; "Rodent damage found at stock count"; This.anchor-20; "G. Tembe"))

Function _request($wave : Integer) : Collection
	var $ids : Collection:=[]
	var $row : Collection
	For each ($row; This._demand($wave))
		var $day : Date:=This.anchor-$row[4]
		var $made : Object:=This._ok(cs.AllocationService.me.newRequest(This.ids[$row[0]]; This.ids[$row[1]]; $row[2]; $row[3]; This.anchor+$row[5]; $day; "Field officer"))
		$ids.push($made.requestID)
		// Two of today's requests are left for the reviewer to approve.
		If (Not(($wave=5) && (($row[0]="CHM") || (($row[0]="NHM") && ($row[1]="DIGN")))))
			This._ok(cs.AllocationService.me.approve($made.requestID; $day; "C. Nhantumbo"))
		End if
	End for each
	return $ids

Function _allocate($daysAgo : Integer)
	var $code : Text
	For each ($code; ["BEI"; "QLM"; "NPL"])
		var $sim : Object:=cs.AllocationService.me.simulate(This.ids[$code]; This.ids.BALANCED2; This.anchor-$daysAgo)
		This._ok(cs.AllocationService.me.commit($sim; "K. Ribeiro"))
	End for each

// The state a coordinator finds this morning.
Function _today()
	This._request(4)
	This._allocate(2)
	var $code : Text
	For each ($code; ["BEI"; "QLM"; "NPL"])
		This._ok(cs.LogisticsService.me.consolidate(This.ids[$code]; This.anchor-1; "J. Bila"))
	End for each
	var $open : cs.ShipmentSelection:=ds.Shipment.query("status = :1"; "Planned").orderBy("ref")
	var $s : cs.ShipmentEntity
	var $i : Integer:=0
	var $volunteers : cs.VolunteerSelection:=ds.Volunteer.query("available = :1"; True).orderBy("code")
	For each ($s; $open)
		This._ok(cs.LogisticsService.me.crew($volunteers[$i].ID; $s.ID; "Driver"; This.anchor; "J. Bila"))
		Case of
			: ($i=0) || ($i=2)
				This._ok(cs.LogisticsService.me.advance($s.ID; "Loading"; Null; This.anchor-1; "B. Macuácua"))
				This._ok(cs.LogisticsService.me.advance($s.ID; "InTransit"; Null; This.anchor-1; "J. Bila"))
			: ($i=1)
				This._ok(cs.LogisticsService.me.advance($s.ID; "Loading"; Null; This.anchor; "B. Macuácua"))
		End case
		$i+=1
	End for each
	// Exceptions a coordinator must deal with.
	var $lot : cs.LotEntity:=ds.Lot.query("item.sku = :1 and warehouse.code = :2"; "MAIZ"; "NPL").first()
	This._ok(cs.StockService.me.receiveInKind(This.ids.KILIMA; This.ids.NPL; This.ids.MAIZ; 80; This.anchor+90; This.anchor-6; "H. Uamusse"))
	$lot:=ds.Lot.query("item.sku = :1 and warehouse.code = :2"; "MAIZ"; "NPL").orderBy("ID desc").first()
	This._ok(cs.StockService.me.setStatus($lot.ID; "Quarantine"; "Moisture reading above limit; awaiting lab result"; This.anchor-5; "Quality officer"))
	var $expired : cs.LotEntity
	$expired:=cs.StockService.me.newLot({itemID: This.ids.PURI; warehouseID: This.ids.QLM; donationID: ds.Donation.query("donor.code = :1"; "SHORE").first().ID; receivedOn: This.anchor-200; expiresOn: This.anchor-3; unitCost: 0.4}; 600; "L. Zandamela")
	// Open demand arrives last: more than the free shelter and food stock can cover.
	This._request(5)
