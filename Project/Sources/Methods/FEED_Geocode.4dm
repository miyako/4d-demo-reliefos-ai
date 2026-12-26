//%attributes = {"invisible":true}
// Looks a place up in the "reliefos_feeds" worker so the dialog never blocks.
#DECLARE($window : Integer; $name : Text)
var $result : Object
Try
	$result:=cs.FeedService.me.geocode($name)
Catch
	$result:={success: False; message: Last errors[0].message}
End try
CALL FORM($window; "GEO_Done"; $result)
