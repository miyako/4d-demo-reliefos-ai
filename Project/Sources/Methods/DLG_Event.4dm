//%attributes = {"invisible":true}
// Shared method of the small entry dialogs. Only the site dialog has work to do: geocoding.
If (FORM Event.objectName="btn_geocode") && (FORM Event.code=On Clicked)
	If (Form.name="")
		Form.found:="Type the town name first."
		return
	End if
	Form.found:="Searching OpenStreetMap…"
	OBJECT SET ENABLED(*; "btn_geocode"; False)
	CALL WORKER("reliefos_feeds"; "FEED_Geocode"; Current form window; Form.name)
End if

// Evidence capture: photograph the dialog and close it.
If (Form.shot#Null)
	Case of
		: (FORM Event.code=On Load)
			If (Form.autoGeocode=True)
				// Evidence run: exercise the worker round trip, then photograph the answer.
				CALL WORKER("reliefos_feeds"; "FEED_Geocode"; Current form window; Form.name)
				SET TIMER(300)
			Else
				SET TIMER(45)
			End if
		: (FORM Event.code=On Timer)
			SET TIMER(0)
			var $picture : Picture
			FORM SCREENSHOT($picture)
			WRITE PICTURE FILE(Form.shot.platformPath; $picture; ".png")
			CANCEL
	End case
End if
