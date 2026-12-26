// Persistence helpers: every refused save aborts the surrounding transaction.
singleton Class constructor()

Function save($entity : 4D.Entity)
	var $status : Object:=$entity.save()
	If (Not($status.success))
		throw(1001; "Save refused: "+String($status.statusText))
	End if

Function make($dataclass : 4D.DataClass; $values : Object) : 4D.Entity
	var $e : 4D.Entity:=$dataclass.new()
	var $key : Text
	For each ($key; $values)
		$e[$key]:=$values[$key]
	End for each
	This.save($e)
	return $e

// A business rule said no.
Function refuse($message : Text)
	throw(1002; $message)

// Runs $work inside a transaction and reports the outcome instead of raising.
Function atomic($work : 4D.Function) : Object
	var $result : Object
	ds.startTransaction()
	Try
		$result:=$work.call()
		ds.validateTransaction()
		If ($result=Null)
			$result:={}
		End if
		$result.success:=True
	Catch
		ds.cancelTransaction()
		var $first : Object:=Last errors[0]
		If ($first.errCode<0)  // programming error rather than a refused rule: keep the trace
			LOG EVENT(Into system standard outputs; "ReliefOS: "+JSON Stringify(Last errors)+" "+JSON Stringify(Call chain)+"\n")
		End if
		$result:={success: False; message: $first.message}
	End try
	return $result

// Sequential business reference such as SH-0007. Call inside a transaction.
Function nextRef($prefix : Text) : Text
	var $counter : cs.CounterEntity:=ds.Counter.query("key = :1"; $prefix).first()
	If ($counter=Null)
		$counter:=ds.Counter.new()
		$counter.key:=$prefix
		$counter.value:=0
	Else
		$counter.reload()
	End if
	$counter.value:=$counter.value+1
	This.save($counter)
	return $prefix+"-"+cs.Fmt.me.pad($counter.value; 4)

Function log($day : Date; $entity : Text; $ref : Text; $kind : Text; $actor : Text; $detail : Text)
	This.make(ds.AuditEvent; {atStamp: Timestamp; onDay: $day; entity: $entity; entityRef: $ref; kind: $kind; actor: $actor; detail: $detail})
