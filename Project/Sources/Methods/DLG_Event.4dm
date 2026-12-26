// Shared method of the small entry dialogs. Only the site dialog has work to do: geocoding.
If (FORM Event.objectName="btn_geocode") && (FORM Event.code=On Clicked)
	If (Form.name="")
		Form.found:="Type the town name first."
		return
	End if
	var $result : Object:=cs.FeedService.me.geocode(Form.name)
	If (Not($result.success))
		Form.found:=$result.message+" You can type the latitude and district yourself."
		return
	End if
	var $p : Object:=$result.places[0]
	Form.lat:=$p.lat
	Form.lon:=$p.lon
	var $parts : Collection:=Split string($p.display; ", ")
	Form.district:=($parts.length>1) ? $parts[1] : $parts[0]
	Form.province:=($parts.length>2) ? $parts[2] : $parts[0]
	Form.found:="OpenStreetMap: "+$p.display+" ("+String($p.lat)+", "+String($p.lon)+")"
End if

// Evidence capture: photograph the dialog and close it.
If (Form.shot#Null)
	Case of
		: (FORM Event.code=On Load)
			SET TIMER(45)
		: (FORM Event.code=On Timer)
			SET TIMER(0)
			var $picture : Picture
			FORM SCREENSHOT($picture)
			WRITE PICTURE FILE(Form.shot.platformPath; $picture; ".png")
			CANCEL
	End case
End if
