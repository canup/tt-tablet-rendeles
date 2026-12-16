*------------------------------------------------------------------------------
*	TT tablet XML - Åzenet: a DEVIL napl¢j†ba, egyÇbkÇnt ablakban
*------------------------------------------------------------------------------
param m.cMsg

if type("m.Devil")="L"
	if m.Devil
		=DevilAct(m.cMsg)
		return .t.
	endif
endif
=valasz(m.cMsg)
return .t.
* EOF TtxMsg
