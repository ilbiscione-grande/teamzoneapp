# Kompaktare filter i Mina bokningar på mobil

Sökningen är direkt tillgänglig på mobil. Status och period öppnas med Filter-knappen, som anger antalet aktiva val. Knapptillståndet exponeras med aria-expanded och kontrollen hänvisar till filterfältens behållare. Valen fortsätter att gälla när panelen stängs och visas i resultattexten. Rensa bokningsurval återställer sökning, status och period. På dator visas alla fält direkt.

Endast organization.tsx och workspace.css ändras. Befintliga boknings-, sök-, behörighets- och grupperingsregler återanvänds. Databas, API och beroenden oförändrade.

216 befintliga tester godkända. Manuella interaktions- och layoutkontroller samt produktionsbygge redovisas nedan.

Före ändringen vid mobiltest 390 × 844: filterfältens behållare är 233 px hög och första bokningsdag börjar vid 940 px.

Produktionsbygge inklusive typkontroll godkänt. Publicerat i befintlig audit/testmiljö som build-2026-11-02-016, SUCCEEDED / READY.

Efter ändring: filterområdet 70 px och första bokningsdag vid 777 px, cirka 163 px högre upp. Manuell kontroll verifierade öppning med Enter, korrekta aria-expanded-tillstånd, två aktiva val (väntande och sju dagar), korrekt nollresultat, bevarade val vid stängning/återöppning och uppdatering, återställning samt sökning på omklädningsrum med stängd panel. Sökningen visade hela den gemensamma bokningen. På dator var filterknappen dold och båda urvalsfälten direkt tillgängliga. Mobilbredd 390 och 320 kontrollerad utan horisontell överströmning; vid 320 var innehålls- och dokumentbredd båda 305 px och filterknappen 44 px hög. Dator- och mobilbilder granskade. Inga verksamhetsdata ändrades.
