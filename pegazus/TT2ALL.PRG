*------------------------------------------------------------------------------
*	TT tablet: minden tîrzsf†jl (CK, KS, VV, CS, FH) a tabletes rendszernek
*------------------------------------------------------------------------------
* DO TT2ALL
* A DEVIL ¢r†nkÇnt h°vja (Cron(8)), a menÅbãl kÇzzel is ind°that¢.
* Minden export a saj†t hib†j†t jelzi (DEVIL alatt a napl¢ba); egy hiba
* nem †ll°tja meg a tîbbit.
*------------------------------------------------------------------------------
do TT2CK
do TT2KS
do TT2VV
do TT2CS
do TT2FH
close data
return
* EOF TT2ALL
