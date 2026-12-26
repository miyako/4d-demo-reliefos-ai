// Every date, number and currency shown to people is formatted here.
singleton Class constructor()

// Zero-padded to at least $digits; larger numbers are never truncated.
Function pad($value : Integer; $digits : Integer) : Text
	var $text : Text:=String($value)
	While (Length($text)<$digits)
		$text:="0"+$text
	End while
	return $text

Function date($d : Date) : Text
	If ($d=!00-00-00!)
		return "—"
	End if
	var $months : Collection:=["Jan"; "Feb"; "Mar"; "Apr"; "May"; "Jun"; "Jul"; "Aug"; "Sep"; "Oct"; "Nov"; "Dec"]
	return String(Day of($d))+" "+$months[Month of($d)-1]+" "+String(Year of($d))

Function iso($d : Date) : Text
	return String(Year of($d); "0000")+"-"+String(Month of($d); "00")+"-"+String(Day of($d); "00")

// Accepts a date already parsed by JSON Parse, or one of the text forms below.
Function asDate($value : Variant) : Date
	return (Value type($value)=Is date) ? $value : This.parseDate(String($value))

// "2026-12-26" or RFC 822 "Sat, 07 Nov 2026 …" → date; !00-00-00! when unreadable.
Function parseDate($text : Text) : Date
	If (Match regex("^\\d{4}-\\d{2}-\\d{2}"; $text))
		return Add to date(!00-00-00!; Num(Substring($text; 1; 4)); Num(Substring($text; 6; 2)); Num(Substring($text; 9; 2)))
	End if
	ARRAY LONGINT($pos; 0)
	ARRAY LONGINT($len; 0)
	If (Match regex("(\\d{1,2}) (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) (\\d{4})"; $text; 1; $pos; $len))
		var $month : Integer:=(Position(Substring($text; $pos{2}; $len{2}); "JanFebMarAprMayJunJulAugSepOctNovDec")\3)+1
		return Add to date(!00-00-00!; Num(Substring($text; $pos{3}; $len{3})); $month; Num(Substring($text; $pos{1}; $len{1})))
	End if
	return !00-00-00!

Function int($value : Real) : Text
	return String(Round($value; 0); "###,###,##0")

Function usd($value : Real) : Text
	return "US$ "+String(Round($value; 0); "###,###,##0")

Function pct($part : Real; $whole : Real) : Text
	return ($whole=0) ? "—" : (String(Round($part*100/$whole; 0))+" %")

// Decimal point regardless of system settings, for URLs, SVG and CSV.
Function num($value : Real; $places : Integer) : Text
	return Replace string(String(Round($value; $places)); ","; ".")

Function stamp() : Text
	return Timestamp
