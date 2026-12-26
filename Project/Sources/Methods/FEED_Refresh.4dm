//%attributes = {"invisible":true}
// Runs in the "reliefos_feeds" worker so the window stays responsive during network calls.
#DECLARE($window : Integer; $what : Text; $appname : Text)
var $result : Object
Try
	Case of
		: ($what="Open-Meteo")
			$result:=cs.FeedService.me.refreshWeather()
		: ($what="OpenStreetMap routes")
			$result:=cs.FeedService.me.refreshRoutes()
		Else
			$result:=cs.FeedService.me.refreshBulletins($appname)
	End case
Catch
	$result:={success: False; message: Last errors[0].message}
End try
CALL FORM($window; "FEED_Done"; $what; $result)
