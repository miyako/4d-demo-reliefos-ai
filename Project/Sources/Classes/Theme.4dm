// Every screen colour comes from here. Printed documents have their own fixed palette.
singleton Class constructor()

Function names() : Collection
	return ["Delta"; "Savanna"; "Night watch"]

Function accents() : Collection
	return ["Theme"; "Signal orange"; "Teal"; "Indigo"; "Leaf"]

Function isDark($appearance : Text; $system : Text) : Boolean
	return ($appearance="Dark") || (($appearance="System") && ($system="dark"))

Function tokens($theme : Text; $accent : Text; $dark : Boolean) : Object
	var $base : Object:={}
	$base["Delta"]:={side: "#10333A"; accent: "#D9601A"}
	$base["Savanna"]:={side: "#3D2F1E"; accent: "#1F7A6D"}
	$base["Night watch"]:={side: "#171A2E"; accent: "#5661C9"}
	var $pick : Object:=($base[$theme]=Null) ? $base["Delta"] : $base[$theme]
	var $accents : Object:={}
	$accents["Signal orange"]:="#D9601A"
	$accents["Teal"]:="#12827F"
	$accents["Indigo"]:="#5661C9"
	$accents["Leaf"]:="#4C8B2B"
	var $t : Object:={side: $pick.side; sideText: "#F4F6F5"; sideMuted: "#9DB4B6"; accent: ($accents[$accent]=Null) ? $pick.accent : $accents[$accent]; dark: $dark}
	If ($dark)
		$t.page:="#121719"
		$t.card:="#1B2225"
		$t.alt:="#212A2E"
		$t.ink:="#E9EEEC"
		$t.muted:="#96A6A8"
		$t.line:="#2F3B3F"
		$t.water:="#16262E"
	Else
		$t.page:="#EFF1EE"
		$t.card:="#FFFFFF"
		$t.alt:="#F6F7F4"
		$t.ink:="#14272B"
		$t.muted:="#596E72"
		$t.line:="#D6DDD9"
		$t.water:="#DCEBF0"
	End if
	$t.good:="#2F8F5B"
	$t.warn:="#C98A14"
	$t.bad:="#C23B30"
	return $t
