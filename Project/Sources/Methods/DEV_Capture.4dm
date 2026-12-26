// Evidence run in the full 4D application: live API calls, sample PDFs and screenshots of the running forms.
// 4D --project=… --data=… --create-data --skip-onstartup --startup-method=DEV_Capture
var $name : Text:=Current process name
If ($name#"capture")
	var $id : Integer:=New process("DEV_Capture"; 0; "capture"; *)
	return
End if
ON ERR CALL("DEV_OnError")
SET MENU BAR(1)
var $shots : 4D.Folder:=Folder("/PACKAGE/docs/screenshots")
$shots.create()
var $pdfs : 4D.Folder:=Folder("/PACKAGE/docs/samples")
$pdfs.create()
Folder("/PACKAGE/Evidence").create()
cs.Prefs.me.use(Folder(fk logs folder).file("capture-preferences.json"))
cs.Prefs.me.set("appearance"; "Light")
var $today : Date:=Current date
cs.Seeder.new($today).run()

var $feed : cs.FeedService:=cs.FeedService.me
var $api : Object:={ranAt: Timestamp; openMeteo: $feed.refreshWeather(); openStreetMapRoutes: $feed.refreshRoutes(); reliefWeb: $feed.refreshBulletins(""); nominatim: $feed.geocode("Buzi")}
// Documented limitation: the ReliefWeb JSON API refuses appnames it has not approved.
$api.reliefWebAPIv2:=$feed.fetch("https://api.reliefweb.int/v2/reports?appname=reliefos-demo&limit=1")
$api.sample:={route: ds.RoadRoute.all().first().toObject("km,hours,source,retrievedAt"); forecast: ds.Forecast.all().first().toObject("day,rainMm,tempMax,retrievedAt"); bulletin: ds.Bulletin.all().first().toObject("title,link,publishedOn")}
File("/PACKAGE/Evidence/api-run.json").setText(JSON Stringify($api; *))

var $docs : cs.DocumentService:=cs.DocumentService.me
var $out : Object:={}
var $make : Collection:=[\
	{file: "waybill"; type: "Waybill"; id: ds.Shipment.query("status = :1"; "Delivered").first().ID}; \
	{file: "accountability"; type: "Accountability"; id: ds.Centre.query("code = :1"; "DON").first().ID}; \
	{file: "donor-impact"; type: "Impact"; id: ds.Donor.query("code = :1"; "MERIDIAN").first().ID}; \
	{file: "allocation-decision"; type: "Decision"; id: ds.AllocationRun.all().orderBy("ID desc").first().ID}; \
	{file: "lot-trace"; type: "Trace"; id: ds.Allocation.query("status = :1"; "Dispatched").lot.first().ID}]
var $item : Object
For each ($item; $make)
	var $issued : Object:=$docs.issue($item.type; $item.id; $today; "Coordinator")
	$out[$item.file]:=$docs.toPDF($issued.documentID; $pdfs.file($item.file+".pdf"))
	$out[$item.file].number:=$issued.number
	OB REMOVE($out[$item.file]; "path")
End for each
File("/PACKAGE/Evidence/pdf-run.json").setText(JSON Stringify($out; *))

var $shell : cs.Shell:=cs.Shell.new()
// The entry dialogs photograph themselves.
var $pick : Object:={values: ["Dondo Secondary School"]; index: 0}
var $dialogs : Collection:=[\
	{form: "NewRequest"; data: {ddCentre: $pick; ddKit: {values: ["Family shelter kit"]; index: 0}; kits: 20; urgency: 3; needed: $today+7}}; \
	{form: "NewGift"; data: {ddDonor: {values: ["Kilima Foods"]; index: 0}; ddWh: {values: ["Beira Central Warehouse"]; index: 0}; ddItem: {values: ["Vegetable oil, 1 L"]; index: 0}; qty: 100; expiry: $today+200}}; \
	{form: "NewCentre"; data: {name: "Buzi"; district: "Buzi"; province: "Sofala"; population: 2000; lat: -20.076; lon: 34.358; found: "OpenStreetMap: Buzi, Sofala, Zona Centro, Moçambique"}}; \
	{form: "Receive"; data: {title: "Delivery of SH-0010"; lines: [{id: 1; centre: "Chimoio Municipal Ground"; kit: "Safe water kit"; planned: 16; got: 16; reason: ""}]}}]
var $dialog : Object
For each ($dialog; $dialogs)
	$dialog.data.shot:=$shots.file("dialog-"+Lowercase($dialog.form)+".png")
	$shell.dialog($dialog.form; $dialog.data)
End for each
$shell.capture:={folder: $shots; step: -1}
var $window : Integer:=Open form window("Shell"; Plain form window; 20; 60)
DIALOG("Shell"; $shell)
CLOSE WINDOW($window)
File("/PACKAGE/Evidence/capture-done.txt").setText(Timestamp)
QUIT 4D
