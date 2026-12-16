*------------------------------------------------------------------------------
*	TT tablet: FH - tabletek XML (Pegazus -> rendszer), XSD 1.5
*------------------------------------------------------------------------------
* DO TT2FH
* A TABLET.DBF tabletjei (NO 1-99), amelyeknek van neve (+87).
*	ARJOG	"L" = limited (MAXKDV % kedvezm‚ny), "F" = free, m s = none
*	AKTIV	1 = szinkroniz lhat, m s = letiltva (£j mez‹n‚l 0: el‹bb be kell  ll¡tani!)
* A list b¢l kimaradt tablet a rendszerben letiltott lesz.
* Kimenet: TTXMLDIR\PEGTT\FHnnnnnn.XML
*------------------------------------------------------------------------------
private m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
private m.cTmp,m.nDb,m.cSor,m.lKesz,m.lDev,m.cJog

store .f. to m.lTtxHiba,m.lKesz
store "" to m.cTtxTmp,m.cTtxXml,m.cTtxHiba,m.cTtxCtrl
store 0 to m.nTtxSzam
m.nTtxH=-1
m.cTmp=Sajat+"TTFHTMP"
m.lDev=.f.
if type("m.Devil")="L"
	m.lDev=m.Devil
endif

if !m.lDev
	wait wind nowait "TT XML: tabletek ”ssze ll¡t sa..."
endif
close data
use tablet alias tablet noup
copy to (m.cTmp) fields NO,ARJOG,MAXKDV,AKTIV;
	for between(NO,1,99) and !empty(NEV)
use (m.cTmp) alias ttfh excl
m.nDb=reccount()

if TtxOpen("FH","Users",m.nDb)
	sele ttfh
	scan
		do case
		case ARJOG="L"
			m.cJog="limited"
		case ARJOG="F"
			m.cJog="free"
		other
			m.cJog="none"
		endcase
		m.cSor="<User"+;
			TtxA("tabletNo",right("0"+allt(str(NO,3,0)),2),.t.)+;
			TtxA("priceRight",m.cJog,.t.)+;
			iif(m.cJog="limited",TtxA("maxDiscountPct",TtxN(MAXKDV,2),.t.),"")+;
			TtxA("active",iif(AKTIV=1,"1","0"),.t.)+;
			"/>"
		if !TtxSor(m.cSor)
			exit
		endif
	endscan
	=TtxSor("</Users>")
	m.lKesz=TtxClose(.t.)
else
	=TtxClose(.f.)
endif

close data
if file(m.cTmp+".dbf")
	dele file (m.cTmp+".dbf")
endif
wait clear
if m.lKesz and !m.lDev
	wait wind "TT XML k‚sz: "+m.cTtxXml+" ("+allt(str(m.nDb))+" tablet)" time 3
endif
return
* EOF TT2FH
