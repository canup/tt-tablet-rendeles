*------------------------------------------------------------------------------
*	TT tablet XML - kimegy-e a cikk a tabletre (CK, KS, CS k”z”s szûr‹je)
*------------------------------------------------------------------------------
* TtCkFlt() -> .T., ha az aktu lis munkaterlet CIKKTRZS-rekordja kimegy (+87):
*	TIPUS=1, a n‚v nem "-"-vel kezd‹dik, van cikk¢d, az  r nem negat¡v.
* A h¡v¢ gondoskodik r¢la, hogy a CIKKTRZS legyen kiv lasztva.
*------------------------------------------------------------------------------
return TIPUS=1 and left(NEV,1)#"-" and !empty(CKKOD) and ELADAR>=0
* EOF TtCkFlt
