*------------------------------------------------------------------------------
*	TT tablet XML - egy sor ki¡r sa (CRLF-fel)
*------------------------------------------------------------------------------
* =TtxSor(cSor) -> .T. ha sikerlt
* Hiba (1000 b jtn l hosszabb sor, ¡r si hiba) eset‚n m.lTtxHiba=.T., ‚s
* a tov bbi h¡v sok m r nem ¡rnak. A lez r st a TtxClose() v‚gzi.
*------------------------------------------------------------------------------
param m.cSor

if m.lTtxHiba
	return .f.
endif
if len(m.cSor)>1000
	m.lTtxHiba=.t.
	m.cTtxHiba="1000 b jtn l hosszabb sor: "+left(m.cSor,60)
	return .f.
endif
if fputs(m.nTtxH,m.cSor)=0
	m.lTtxHiba=.t.
	m.cTtxHiba="Ör si hiba (FERROR="+allt(str(ferror()))+")"
	return .f.
endif
return .t.
* EOF TtxSor
