//%attributes = {"invisible":true}
// Per-row typography of the shared document row form.
var $head : Boolean:=(Form.kind="th")
var $total : Boolean:=(Form.kind="total")
OBJECT SET VISIBLE(*; "shade"; $head)
OBJECT SET VISIBLE(*; "rule"; $total)
OBJECT SET FONT STYLE(*; "c@"; ($head || $total) ? Bold : Plain)
// A note or a single-cell line may use the full width.
If (Form.kind="note") || ((Form.c2="") && (Form.c3="") && (Form.c4="") && (Form.c5=""))
	OBJECT SET COORDINATES(*; "c1"; 3; 2; 552; 15)
Else
	OBJECT SET COORDINATES(*; "c1"; 3; 2; 273; 15)
End if
