// Loads each form definition to catch structural errors without opening windows.
var $out : Collection:=[]
var $name : Text
For each ($name; ["Shell"; "NewRequest"; "NewGift"; "NewCentre"; "Receive"; "DocHead"; "DocSection"; "DocRow"; "DocFig"; "DocFoot"])
	FORM LOAD($name)
	ARRAY TEXT($objects; 0)
	FORM GET OBJECTS($objects)
	$out.push({form: $name; objects: Size of array($objects)})
	FORM UNLOAD
End for each
File("/PACKAGE/Evidence/forms.json").setText(JSON Stringify($out; *))
QUIT 4D
