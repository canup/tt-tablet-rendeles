*------------------------------------------------------------------------------
*	TT tablet XML - kimegy-e a cikk a tabletre (CK, KS, CS kîzîs sz˚rãje)
*------------------------------------------------------------------------------
* TtCkFlt() -> .T., ha az aktu†lis munkaterÅlet CIKKTRZS-rekordja kimegy (+87):
*	TIPUS=1, a nÇv nem "-"-vel kezdãdik, van cikk¢d.
* A negat°v †r£ cikk (engedmÇny) is kimegy (+91, XSD 1.6): a tablet nem
* mutatja, csak csomag tÇtelekÇnt haszn†lja.
* A h°v¢ gondoskodik r¢la, hogy a CIKKTRZS legyen kiv†lasztva.
*------------------------------------------------------------------------------
return TIPUS=1 and left(NEV,1)#"-" and !empty(CKKOD)
* EOF TtCkFlt
