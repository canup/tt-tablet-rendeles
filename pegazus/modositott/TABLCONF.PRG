* A tabletek azonos°t†sa

close data
=megnyit("tablet","tablet","Tabletek",.f.)
wait clear

=HelpWin()
=HelpKi(0,"[ Esc ]: kilÇpÇs")
defi wind aaa from 2,08 to 20,68 shadow
brow fields NO:W=.f.:H="No",;
			NEV:20:H="Haszn†l¢ neve",;
			ID:12:W=empty(STATUS):H="Eszkîz azon.",;
			STATUS:W=.f.:H="S",;
			ARJOG:V=ARJOG$" NLF":E="µrjog: Åres/N = nincs, L = korl†tozott, F = szabad":P="!":H="J",;
			MAXKDV:V=between(MAXKDV,0,100):E="Max. kedvezmÇny: 0-100 %":P="999.99":H="Max%",;
			AKTIV:V=inlist(AKTIV,0,1):E="Akt°v: 1 = igen, 0 = nem":P="9":H="A";
			wind aaa;
			nome nodel noapp;
			title "Android eszkîzîk";
			color scheme 10
rele wind aaa
rele wind segit
close data