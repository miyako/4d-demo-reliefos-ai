// Public information from OpenStreetMap services, Open-Meteo and ReliefWeb.
// Every stored record keeps its source URL and retrieval time; no rule needs a service to be up.
property timeout : Integer
property agent : Text

singleton Class constructor()
	This.timeout:=25
	This.agent:="ReliefOS-demo/1.0 (4D desktop application)"

Function fetch($url : Text) : Object
	var $request : 4D.HTTPRequest
	var $headers : Object:={}
	$headers["User-Agent"]:=This.agent
	Try
		$request:=4D.HTTPRequest.new($url; {method: "GET"; dataType: "text"; timeout: This.timeout; headers: $headers}).wait(This.timeout+5)
		If ($request.response=Null)
			return {success: False; message: "No response from "+Split string($url; "?")[0]}
		End if
		If ($request.response.status#200)
			return {success: False; message: "HTTP "+String($request.response.status)+" from "+Split string($url; "?")[0]}
		End if
		return {success: True; text: String($request.response.body)}
	Catch
		return {success: False; message: "Request failed: "+Last errors[0].message}
	End try

Function fetchJSON($url : Text) : Object
	var $response : Object:=This.fetch($url)
	If (Not($response.success))
		return $response
	End if
	Try
		return {success: True; body: JSON Parse($response.text)}
	Catch
		return {success: False; message: "The response was not JSON."}
	End try

// Num() raises error 59 on a JSON null.
Function _num($value : Variant) : Real
	return ($value=Null) ? 0 : Num($value)

Function _day($value : Variant) : Date
	return (Value type($value)=Is date) ? $value : cs.Fmt.me.parseDate(String($value))

// ----------------------------------------------------------------- Open-Meteo
// $body is one object, or a collection of them when several coordinates were requested.
Function parseForecast($body : Variant; $centreIDs : Collection) : Collection
	var $out : Collection:=[]
	var $list : Collection:=(Value type($body)=Is collection) ? $body : [$body]
	If ($list.length#$centreIDs.length)
		return $out
	End if
	var $i; $d : Integer
	For ($i; 0; $list.length-1)
		var $daily : Object:=$list[$i].daily
		If ($daily=Null) || (Value type($daily.time)#Is collection)
			continue
		End if
		For ($d; 0; $daily.time.length-1)
			var $day : Date:=This._day($daily.time[$d])
			If ($day#!00-00-00!) && ($daily.precipitation_sum[$d]#Null)
				$out.push({centreID: $centreIDs[$i]; day: $day; rainMm: This._num($daily.precipitation_sum[$d]); windKmh: This._num($daily.wind_speed_10m_max[$d]); tempMax: This._num($daily.temperature_2m_max[$d])})
			End if
		End for
	End for
	return $out

Function refreshWeather() : Object
	var $centres : cs.CentreSelection:=ds.Centre.all().orderBy("code")
	var $lat : Collection:=[]
	var $lon : Collection:=[]
	var $c : cs.CentreEntity
	For each ($c; $centres)
		$lat.push(cs.Fmt.me.num($c.lat; 4))
		$lon.push(cs.Fmt.me.num($c.lon; 4))
	End for each
	var $url : Text:="https://api.open-meteo.com/v1/forecast?latitude="+$lat.join(",")+"&longitude="+$lon.join(",")+"&daily=precipitation_sum,wind_speed_10m_max,temperature_2m_max&forecast_days=7&timezone=auto"
	var $response : Object:=This.fetchJSON($url)
	If (Not($response.success))
		return $response
	End if
	var $rows : Collection:=This.parseForecast($response.body; $centres.extract("ID"))
	If ($rows.length=0)
		return {success: False; message: "The forecast response held no usable days."}
	End if
	return cs.Db.me.atomic(Formula(cs.FeedService.me._replace(ds.Forecast; $rows; "https://api.open-meteo.com/v1/forecast")))

// Replaces one cache atomically, so a failed refresh keeps the previous data.
Function _replace($dataclass : 4D.DataClass; $rows : Collection; $url : Text) : Object
	If ($dataclass.all().drop().length>0)
		throw(1002; "The previous cache is locked; nothing was replaced.")
	End if
	var $when : Text:=cs.Fmt.me.stamp()
	var $row : Object
	For each ($row; $rows)
		var $entity : 4D.Entity:=$dataclass.new()
		$entity.fromObject($row)
		$entity.source:=Substring($url; 1; 250)
		$entity.retrievedAt:=$when
		cs.Db.me.save($entity)
	End for each
	return {count: $rows.length}

// ----------------------------------------------------------------- OpenStreetMap (OSRM routing, Nominatim)
Function parseRoute($body : Object) : Object
	If ($body=Null) || (String($body.code)#"Ok") || (Value type($body.routes)#Is collection) || ($body.routes.length=0)
		return Null
	End if
	var $r : Object:=$body.routes[0]
	If (This._num($r.distance)<=0) || ($r.duration=Null) || ($r.geometry=Null) || (Value type($r.geometry.coordinates)#Is collection)
		return Null
	End if
	var $points : Collection:=[]
	var $p : Collection
	For each ($p; $r.geometry.coordinates)
		$points.push(cs.Fmt.me.num($p[0]; 4)+" "+cs.Fmt.me.num($p[1]; 4))
	End for each
	return {km: Round($r.distance/1000; 1); hours: Round($r.duration/3600; 1); geometry: $points.join(",")}

// One route per centre from its nearest warehouse, paced at one request per second.
Function refreshRoutes() : Object
	var $centre : cs.CentreEntity
	var $done : Integer:=0
	var $failed : Collection:=[]
	For each ($centre; ds.Centre.all().orderBy("code"))
		var $w : cs.WarehouseEntity:=cs.LogisticsService.me.nearestWarehouse($centre)
		var $url : Text:="https://router.project-osrm.org/route/v1/driving/"+cs.Fmt.me.num($w.lon; 5)+","+cs.Fmt.me.num($w.lat; 5)+";"+cs.Fmt.me.num($centre.lon; 5)+","+cs.Fmt.me.num($centre.lat; 5)+"?overview=simplified&geometries=geojson"
		var $response : Object:=This.fetchJSON($url)
		var $route : Object:=$response.success ? This.parseRoute($response.body) : Null
		If ($route=Null)
			$failed.push($centre.name)
		Else
			var $result : Object:=This.storeRoute($w.ID; $centre.ID; $route; $url)
			$done+=Num($result.success)
		End if
		DELAY PROCESS(Current process; 60)
	End for each
	return {success: $done>0; count: $done; message: ($failed.length=0) ? "" : ("No route for "+$failed.join(", "))}

Function storeRoute($warehouseID : Integer; $centreID : Integer; $route : Object; $url : Text) : Object
	var $me : cs.FeedService:=This
	return cs.Db.me.atomic(Formula($me._storeRoute($warehouseID; $centreID; $route; $url)))

Function _storeRoute($warehouseID : Integer; $centreID : Integer; $route : Object; $url : Text) : Object
	If (ds.RoadRoute.query("warehouseID = :1 and centreID = :2"; $warehouseID; $centreID).drop().length>0)
		throw(1002; "The stored route is locked; it was not replaced.")
	End if
	cs.Db.me.make(ds.RoadRoute; {warehouseID: $warehouseID; centreID: $centreID; km: $route.km; hours: $route.hours; geometry: $route.geometry; source: Substring($url; 1; 250); retrievedAt: cs.Fmt.me.stamp()})
	return {}

Function parsePlaces($body : Variant) : Collection
	var $out : Collection:=[]
	If (Value type($body)#Is collection)
		return $out
	End if
	var $p : Object
	For each ($p; $body)
		If (String($p.display_name)#"") && ($p.lat#Null) && ($p.lon#Null) && (Abs(This._num($p.lat))<=90) && (Abs(This._num($p.lon))<=180)
			// "town, [district,] province[, Zona …], country": drop the country and the regional grouping.
			var $parts : Collection:=Split string($p.display_name; ","; sk trim spaces)
			If ($parts.length>1)
				$parts.pop()
			End if
			$parts:=$parts.filter(Formula(Position("Zona "; $1.value)#1))
			var $n : Integer:=$parts.length
			var $district : Text:=($n>2) ? $parts[$n-2] : (($n>0) ? $parts[0] : "")
			var $province : Text:=($n>0) ? $parts[$n-1] : ""
			$out.push({name: String($p.name || Split string($p.display_name; ",")[0]); display: String($p.display_name); lat: Num($p.lat); lon: Num($p.lon); district: $district; province: $province})
		End if
	End for each
	return $out

Function geocode($query : Text) : Object
	var $q : Text:=Replace string(Replace string(Replace string($query; "%"; "%25"); "&"; "%26"); " "; "%20")
	var $response : Object:=This.fetchJSON("https://nominatim.openstreetmap.org/search?q="+$q+"&countrycodes=mz&format=jsonv2&limit=3")
	If (Not($response.success))
		return $response
	End if
	var $places : Collection:=This.parsePlaces($response.body)
	If ($places.length=0)
		return {success: False; message: "OpenStreetMap found no place called "+$query+" in Mozambique."}
	End if
	return {success: True; places: $places}

// ----------------------------------------------------------------- ReliefWeb
// The public RSS feed needs no key. The JSON API v2 needs an approved appname.
Function parseRSS($xml : Text) : Collection
	var $out : Collection:=[]
	var $root : Text
	Try
		$root:=DOM Parse XML variable($xml)
		var $found : Text:=DOM Find XML element($root; "/rss/channel/item")
		var $count : Integer:=(OK=1) ? DOM Count XML elements(DOM Get parent XML element($found); "item") : 0
		var $i : Integer
		For ($i; 1; $count)
			var $item : Text:=DOM Get XML element(DOM Get parent XML element($found); "item"; $i)
			var $row : Object:={guid: ""; title: ""; link: ""; publishedOn: !00-00-00!; origin: ""}
			var $child : Text:=DOM Get first child XML element($item)
			While (OK=1)
				var $name; $value : Text
				DOM GET XML ELEMENT NAME($child; $name)
				DOM GET XML ELEMENT VALUE($child; $value)
				Case of
					: ($name="title")
						$row.title:=$value
					: ($name="link")
						$row.link:=$value
					: ($name="guid")
						$row.guid:=$value
					: ($name="author")
						$row.origin:=Substring($value; 1; 80)
					: ($name="pubDate")
						$row.publishedOn:=cs.Fmt.me.parseDate($value)
				End case
				$child:=DOM Get next sibling XML element($child)
			End while
			If ($row.title#"") && (Position("https://reliefweb.int/"; $row.link)=1)
				$row.title:=Substring($row.title; 1; 250)
				$row.guid:=Substring($row.guid || $row.link; 1; 250)
				$row.link:=Substring($row.link; 1; 250)
				$out.push($row)
			End if
		End for
		DOM CLOSE XML($root)
	Catch
		return []
	End try
	return $out

Function parseAPI($body : Object) : Collection
	var $out : Collection:=[]
	If ($body=Null) || (Value type($body.data)#Is collection)
		return $out
	End if
	var $d : Object
	For each ($d; $body.data)
		var $f : Object:=$d.fields
		If ($f#Null) && (String($f.title)#"")
			var $link : Text:=String($f.url)
			$out.push({guid: Substring($link || String($d.id); 1; 250); title: Substring($f.title; 1; 250); link: Substring($link; 1; 250); publishedOn: This._day(($f.date=Null) ? "" : $f.date.original); origin: "ReliefWeb API v2"})
		End if
	End for each
	return $out

Function refreshBulletins($appname : Text) : Object
	var $rows : Collection
	var $url : Text
	var $note : Text:=""
	If ($appname#"")
		$url:="https://api.reliefweb.int/v2/reports?appname="+$appname+"&filter[field]=country&filter[value]=Mozambique&limit=20&sort[]=date:desc&fields[include][]=title&fields[include][]=url&fields[include][]=date"
		var $api : Object:=This.fetchJSON($url)
		If ($api.success)
			$rows:=This.parseAPI($api.body)
		Else
			$note:="API v2 refused ("+$api.message+"); used the public RSS feed. "
		End if
	End if
	If ($rows=Null) || ($rows.length=0)
		$url:="https://reliefweb.int/updates/rss.xml?advanced-search=%28PC164%29"
		var $rss : Object:=This.fetch($url)
		If (Not($rss.success))
			return $rss
		End if
		$rows:=This.parseRSS($rss.text)
	End if
	If ($rows.length=0)
		return {success: False; message: "ReliefWeb returned no readable items."}
	End if
	var $result : Object:=cs.Db.me.atomic(Formula(cs.FeedService.me._replace(ds.Bulletin; $rows; $url)))
	If ($result.success)
		$result.message:=$note
	End if
	return $result
