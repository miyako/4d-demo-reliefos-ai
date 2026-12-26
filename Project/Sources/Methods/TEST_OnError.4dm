//%attributes = {"invisible":true}
// A raised error must fail the run even though execution continues past it.
var $log : 4D.File:=Folder(fk logs folder).file("test-errors.log")
$log.setText((($log.exists) ? $log.getText() : "")+Error method+" line "+String(Error line)+"\n")
LOG EVENT(Into system standard outputs; "ERROR "+JSON Stringify(Last errors)+" in "+Error method+" line "+String(Error line)+"\n")
