//%attributes = {"invisible":true}
#DECLARE($report : Object; $name : Text; $ok : Boolean; $detail : Text)
$report.results.push({name: $name; passed: $ok; detail: $detail})
If (Not($ok))
	$report.failed+=1
	LOG EVENT(Into system standard outputs; "FAIL "+$name+" "+$detail+"\n")
End if
