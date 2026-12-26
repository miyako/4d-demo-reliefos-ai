Class extends Entity

// Transparent vulnerability points used to order the distribution queue.
Function get vulnerability() : Integer
	return (This.under5*2)+(This.elderly*2)+(Num(This.pregnant)*3)+(Num(This.disabled)*3)+This.members

Function get flags() : Text
	var $f : Collection:=[]
	If (This.under5>0)
		$f.push(String(This.under5)+" under 5")
	End if
	If (This.elderly>0)
		$f.push(String(This.elderly)+" elderly")
	End if
	If (This.pregnant)
		$f.push("pregnant")
	End if
	If (This.disabled)
		$f.push("disability")
	End if
	return $f.join(", ")
