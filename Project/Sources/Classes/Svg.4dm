// SVG pictures drawn from stored records: relief map, charts, load gauges, lifecycle.
singleton Class constructor()

Function esc($text : Text) : Text
	return Replace string(Replace string(Replace string(Replace string($text; "&"; "&amp;"); "<"; "&lt;"); ">"; "&gt;"); "\""; "&quot;")

Function n($value : Real) : Text
	return cs.Fmt.me.num($value; 1)

Function document($width : Integer; $height : Integer; $body : Text) : Text
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\""+String($width)+"\" height=\""+String($height)+"\" viewBox=\"0 0 "+String($width)+" "+String($height)+"\" font-family=\"Helvetica\">"+$body+"</svg>"

Function render($svg : Text) : Picture
	var $picture : Picture
	If ($svg="")
		return $picture
	End if
	var $root : Text:=DOM Parse XML variable($svg)
	If (OK=1)
		SVG EXPORT TO PICTURE($root; $picture; Copy XML data source)
		DOM CLOSE XML($root)
	End if
	return $picture

Function rect($x : Real; $y : Real; $w : Real; $h : Real; $fill : Text; $extra : Text) : Text
	return "<rect x=\""+This.n($x)+"\" y=\""+This.n($y)+"\" width=\""+This.n($w)+"\" height=\""+This.n($h)+"\" fill=\""+$fill+"\" "+$extra+"/>"

Function text($x : Real; $y : Real; $value : Text; $size : Integer; $fill : Text; $extra : Text) : Text
	return "<text x=\""+This.n($x)+"\" y=\""+This.n($y)+"\" font-size=\""+String($size)+"\" fill=\""+$fill+"\" "+$extra+">"+This.esc($value)+"</text>"

Function circle($x : Real; $y : Real; $r : Real; $fill : Text; $extra : Text) : Text
	return "<circle cx=\""+This.n($x)+"\" cy=\""+This.n($y)+"\" r=\""+This.n($r)+"\" fill=\""+$fill+"\" "+$extra+"/>"

Function path($d : Text; $stroke : Text; $extra : Text) : Text
	return "<path d=\""+$d+"\" fill=\"none\" stroke=\""+$stroke+"\" "+$extra+"/>"

// Horizontal bar chart of [{name; kits}].
Function bars($rows : Collection; $width : Integer; $t : Object) : Text
	var $height : Integer:=184
	var $body : Text:=This.rect(0; 0; $width; $height; $t.card; "")
	If ($rows.length=0)
		return This.document($width; $height; $body+This.text(10; 30; "Nothing has reached a household yet."; 11; $t.muted; ""))
	End if
	var $max : Real:=$rows.max("kits")
	var $i : Integer
	For ($i; 0; $rows.length-1)
		var $y : Real:=6+($i*22)
		var $w : Real:=($max=0) ? 0 : (($width-240)*$rows[$i].kits/$max)
		$body+=This.text(4; $y+13; $rows[$i].name; 11; $t.ink; "")
		$body+=This.rect(190; $y+2; $w; 14; $t.accent; "rx=\"3\"")
		$body+=This.text(196+$w; $y+13; String(Round($rows[$i].kits; 0)); 11; $t.muted; "")
	End for
	return This.document($width; $height; $body)

// ---------------------------------------------------------------- relief map
Function geometry($width : Integer; $height : Integer) : Object
	return {width: $width; height: $height; west: 32.6; east: 41.4; north: -14.3; south: -20.4}

Function x($g : Object; $lon : Real) : Real
	return ($lon-$g.west)/($g.east-$g.west)*$g.width

Function y($g : Object; $lat : Real) : Real
	return ($g.north-$lat)/($g.north-$g.south)*$g.height

// Schematic coastline of central Mozambique, drawn by hand for orientation only.
Function coast() : Collection
	return [[40.75; -14.3]; [40.65; -15.0]; [40.1; -16.0]; [39.7; -16.5]; [39.0; -16.9]; [38.2; -17.2]; [37.5; -17.6]; [36.95; -18.0]; [36.4; -18.7]; [36.1; -18.95]; [35.4; -19.45]; [34.9; -19.85]; [34.75; -20.4]]

Function _routePath($g : Object; $w : cs.WarehouseEntity; $c : cs.CentreEntity) : Text
	var $route : Object:=cs.LogisticsService.me.route($w; $c)
	If ($route.geometry="")
		return "M"+This.n(This.x($g; $w.lon))+" "+This.n(This.y($g; $w.lat))+" L"+This.n(This.x($g; $c.lon))+" "+This.n(This.y($g; $c.lat))
	End if
	var $out : Collection:=[]
	var $pair : Text
	For each ($pair; Split string($route.geometry; ","))
		var $p : Collection:=Split string($pair; " ")
		$out.push((($out.length=0) ? "M" : "L")+This.n(This.x($g; Num($p[0]; ".")))+" "+This.n(This.y($g; Num($p[1]; "."))))
	End for each
	return $out.join(" ")

// Element ids: c_<centreID>, w_<warehouseID>, s_<shipmentID>.
Function map($width : Integer; $height : Integer; $selectedCentre : Integer; $day : Date; $t : Object) : Picture
	var $g : Object:=This.geometry($width; $height)
	var $s : Text:=This.rect(0; 0; $width; $height; $t.alt; "")
	var $sea : Text:=""
	var $p : Collection
	For each ($p; This.coast())
		$sea+=(($sea="") ? "M" : " L")+This.n(This.x($g; $p[0]))+" "+This.n(This.y($g; $p[1]))
	End for each
	$s+="<path d=\""+$sea+" L"+This.n($width)+" "+This.n($height)+" L"+This.n($width)+" 0 Z\" fill=\""+$t.water+"\"/>"
	$s+=This.text($width-140; $height-46; "Mozambique Channel"; 12; $t.muted; "font-style=\"italic\"")
	var $w : cs.WarehouseEntity
	var $c : cs.CentreEntity
	For each ($c; ds.Centre.all())
		$w:=cs.LogisticsService.me.nearestWarehouse($c)
		$s+=This.path(This._routePath($g; $w; $c); ($c.access="Cut") ? $t.bad : $t.muted; "stroke-width=\"1.2\" opacity=\"0.55\""+(($c.access="Open") ? "" : " stroke-dasharray=\"4 4\""))
	End for each
	var $line : cs.ShipmentLineEntity
	var $shipment : cs.ShipmentEntity
	var $k : Integer:=0
	For each ($shipment; ds.Shipment.query("status = :1"; "InTransit").orderBy("ref"))
		$w:=$shipment.warehouse
		$line:=$shipment.lines.orderBy("stopOrder desc").first()
		$s+=This.path(This._routePath($g; $w; $line.request.centre); $t.accent; "stroke-width=\"3\" stroke-linecap=\"round\"")
	End for each
	For each ($c; ds.Centre.all())
		var $open : Integer:=0
		var $r : cs.AidRequestEntity
		For each ($r; $c.requests.query("status # :1 and status # :2 and status # :3"; "Fulfilled"; "Cancelled"; "Submitted"))
			$open+=$r.kits-$r.received
		End for each
		var $px : Real:=This.x($g; $c.lon)
		var $py : Real:=This.y($g; $c.lat)
		var $colour : Text:=($c.access="Cut") ? $t.bad : (($open>40) ? $t.warn : $t.good)
		var $radius : Real:=5+(Square root($open)*0.7)
		$s+=This.circle($px; $py; $radius; $colour; "id=\"c_"+String($c.ID)+"\" fill-opacity=\"0.85\" stroke=\""+(($c.ID=$selectedCentre) ? $t.ink : $t.card)+"\" stroke-width=\""+(($c.ID=$selectedCentre) ? "3" : "1.5")+"\"")
		var $left : Boolean:=($c.code="BUZ") || ($c.code="CHM") || ($c.code="NIC") || ($c.code="RIB")
		$s+=This.text($left ? ($px-$radius-3) : ($px+$radius+3); $py+4+(($c.code="DON") ? -8 : (($c.code="BUZ") ? 6 : 0)); Split string($c.name; " ")[0]; 11; $t.ink; ($left ? "text-anchor=\"end\"" : "")+" id=\"c_"+String($c.ID)+"_t\"")
	End for each
	For each ($w; ds.Warehouse.all())
		$px:=This.x($g; $w.lon)
		$py:=This.y($g; $w.lat)
		$s+=This.rect($px-7; $py-7; 14; 14; $t.ink; "id=\"w_"+String($w.ID)+"\" rx=\"2\"")
		$s+=This.text($px+10; $py+16; $w.city+" store"; 11; $t.ink; "font-weight=\"bold\"")
	End for each
	For each ($shipment; ds.Shipment.query("status = :1"; "InTransit").orderBy("ref"))
		$line:=$shipment.lines.orderBy("stopOrder desc").first()
		$w:=$shipment.warehouse
		var $mx : Real:=This.x($g; $w.lon+(($line.request.centre.lon-$w.lon)*0.6))
		var $my : Real:=This.y($g; $w.lat+(($line.request.centre.lat-$w.lat)*0.6))-14
		$s+=This.rect($mx-28; $my-10-($k*3); 56; 18; $t.accent; "rx=\"9\" id=\"s_"+String($shipment.ID)+"\"")
		$s+=This.text($mx; $my+3-($k*3); $shipment.ref; 10; "#FFFFFF"; "text-anchor=\"middle\" font-weight=\"bold\" id=\"s_"+String($shipment.ID)+"_t\"")
		$k+=1
	End for each
	var $legend : Collection:=[["Covered"; $t.good]; ["Large open need"; $t.warn]; ["Access cut"; $t.bad]; ["On the road"; $t.accent]]
	var $i : Integer
	For ($i; 0; $legend.length-1)
		$s+=This.circle(14; $height-64+($i*16); 5; $legend[$i][1]; "")
		$s+=This.text(24; $height-60+($i*16); $legend[$i][0]; 10; $t.ink; "")
	End for
	$s+=This.text($width-6; $height-6; "Schematic · routes © OpenStreetMap contributors (OSRM) once refreshed"; 9; $t.muted; "text-anchor=\"end\"")
	return This.render(This.document($width; $height; $s))

// ---------------------------------------------------------------- allocation coverage
Function coverage($rows : Collection; $width : Integer; $t : Object) : Picture
	var $rowH : Integer:=15
	var $hidden : Integer:=($rows.length>21) ? ($rows.length-21) : 0
	If ($hidden>0)
		$rows:=$rows.slice(0; 21)
	End if
	var $height : Integer:=($rows.length*$rowH)+24
	$height:=($height<220) ? 220 : $height
	var $s : Text:=This.rect(0; 0; $width; $height; $t.card; "")
	If ($rows.length=0)
		return This.render(This.document($width; $height; $s+This.text(10; 24; "No open demand for this warehouse."; 12; $t.muted; "")))
	End if
	var $max : Real:=$rows.max("wanted")
	var $i : Integer
	For ($i; 0; $rows.length-1)
		var $row : Object:=$rows[$i]
		var $y : Real:=4+($i*$rowH)
		var $full : Real:=($width-190)*$row.wanted/$max
		$s+=This.text(2; $y+11; Split string($row.centre; " ")[0]+" · "+$row.kit; 10; $t.ink; "")
		$s+=This.rect(170; $y+2; $full; 10; $t.line; "rx=\"3\"")
		$s+=This.rect(170; $y+2; $full*$row.kits/$row.wanted; 10; ($row.access="Cut") ? $t.bad : (($row.kits=$row.wanted) ? $t.good : $t.accent); "rx=\"3\"")
	End for
	return This.render(This.document($width; $height; $s))

// Expiry horizon: units per 30-day bucket for one item.
Function expiry($lots : Collection; $width : Integer; $height : Integer; $t : Object) : Picture
	var $labels : Collection:=["expired"; "≤30 d"; "31–60"; "61–90"; "91–180"; "181+"; "no expiry"]
	var $units : Collection:=[0; 0; 0; 0; 0; 0; 0]
	var $lot : Object
	For each ($lot; $lots)
		var $d : Integer:=$lot.daysLeft
		var $b : Integer:=($d=99999) ? 6 : (($d<=0) ? 0 : (($d<=30) ? 1 : (($d<=60) ? 2 : (($d<=90) ? 3 : (($d<=180) ? 4 : 5)))))
		$units[$b]:=$units[$b]+$lot.onHand
	End for each
	var $max : Real:=$units.max()
	var $s : Text:=This.rect(0; 0; $width; $height; $t.card; "")
	var $slot : Real:=$width/7
	var $i : Integer
	For ($i; 0; 6)
		var $h : Real:=($max=0) ? 0 : (($height-36)*$units[$i]/$max)
		var $colour : Text:=($i=0) ? $t.bad : (($i<=2) ? $t.warn : $t.accent)
		$s+=This.rect(($i*$slot)+8; $height-18-$h; $slot-16; $h; $colour; "rx=\"3\"")
		$s+=This.text(($i*$slot)+($slot/2); $height-5; $labels[$i]; 10; $t.muted; "text-anchor=\"middle\"")
		If ($units[$i]>0)
			$s+=This.text(($i*$slot)+($slot/2); $height-22-$h; String($units[$i]); 10; $t.ink; "text-anchor=\"middle\"")
		End if
	End for
	return This.render(This.document($width; $height; $s))

// Shipment lifecycle and truck utilisation.
Function shipment($status : Text; $load : Object; $width : Integer; $t : Object) : Picture
	var $steps : Collection:=["Planned"; "Loading"; "InTransit"; "Delivered"]
	var $at : Integer:=$steps.indexOf($status)
	var $s : Text:=This.rect(0; 0; $width; 96; $t.card; "")
	var $slot : Real:=$width/4
	var $i : Integer
	For ($i; 0; 3)
		var $x : Real:=($i*$slot)+($slot/2)
		If ($i<3)
			$s+=This.rect($x+10; 13; $slot-20; 3; ($i<$at) ? $t.accent : $t.line; "")
		End if
		$s+=This.circle($x; 14; 8; ($i<=$at) ? $t.accent : $t.line; "")
		$s+=This.text($x; 38; ($steps[$i]="InTransit") ? "In transit" : $steps[$i]; 11; ($i=$at) ? $t.ink : $t.muted; "text-anchor=\"middle\""+(($i=$at) ? " font-weight=\"bold\"" : ""))
	End for
	var $k : Integer
	For ($k; 0; 1)
		var $pct : Real:=($k=0) ? $load.kgPct : $load.m3Pct
		var $y : Integer:=52+($k*20)
		$s+=This.text(4; $y+10; ($k=0) ? "Weight" : "Volume"; 11; $t.muted; "")
		$s+=This.rect(60; $y; $width-120; 12; $t.line; "rx=\"6\"")
		$s+=This.rect(60; $y; ($width-120)*(($pct>100) ? 100 : $pct)/100; 12; ($pct>100) ? $t.bad : $t.good; "rx=\"6\"")
		$s+=This.text($width-52; $y+10; String($pct)+" %"; 11; $t.ink; "")
	End for
	return This.render(This.document($width; 96; $s))

// Donation-to-household pipeline strip. Element ids p_<page>_<n> open the page behind a figure.
Function pipeline($stages : Collection; $width : Integer; $t : Object) : Picture
	var $slot : Real:=$width/$stages.length
	var $s : Text:=""
	var $i : Integer
	For ($i; 0; $stages.length-1)
		var $x : Real:=$i*$slot
		var $id : Text:="p_"+String($stages[$i].page)+"_"+String($i)
		var $d : Text:="M"+This.n($x)+" 0 L"+This.n($x+$slot-12)+" 0 L"+This.n($x+$slot-2)+" 26 L"+This.n($x+$slot-12)+" 52 L"+This.n($x)+" 52 L"+This.n($x+10)+" 26 Z"
		$s+="<path id=\""+$id+"\" d=\""+$d+"\" fill=\""+$t.card+"\" stroke=\""+$t.line+"\"/>"
		$s+=This.text($x+22; 24; $stages[$i].value; 18; $t.ink; "font-weight=\"bold\" id=\""+$id+"_v\"")
		$s+=This.text($x+22; 42; $stages[$i].label; 10; $t.muted; "id=\""+$id+"_l\"")
		$s+=This.rect($x+22; 47; 28; 3; $t.accent; "")
	End for
	return This.render(This.document($width; 54; $s))
