//%attributes = {"invisible":true}
var $handler : Text:=Method called on error
ON ERR CALL("")  // an error in here must not call the handler again
var $log : 4D.File:=File("/PACKAGE/Evidence/capture-errors.log")
var $text : Text:=($log.exists) ? $log.getText() : ""
$log.setText($text+JSON Stringify(Last errors)+" in "+Error method+" line "+String(Error line)+" "+Error formula+"\n")
ON ERR CALL($handler)
