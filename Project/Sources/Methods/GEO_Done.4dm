//%attributes = {"invisible":true}
// Runs in the site dialog with the answer from FEED_Geocode.
#DECLARE($result : Object)
OBJECT SET ENABLED(*; "btn_geocode"; True)
If (Not($result.success))
	Form.found:=$result.message+" You can type the latitude and district yourself."
	return
End if
var $p : Object:=$result.places[0]
Form.lat:=$p.lat
Form.lon:=$p.lon
Form.district:=$p.district
Form.province:=$p.province
Form.found:="OpenStreetMap: "+$p.display+" ("+String($p.lat)+", "+String($p.lon)+")"
