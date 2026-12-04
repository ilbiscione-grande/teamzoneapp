# Hela bokningsraden öppnar bokningen

Översikt och Mina bokningar använder samma bokningskort. Hela raden är en vanlig knapp, med tydlig öppna-text och tangentbordsfokus. Datum, tid, resursomfattning, status och resursantal visas tillsammans. På Mina bokningar behålls lag, bokare, aktivitetskoppling och serieinformation. Datum finns även i kortets tillgängliga text när det visuellt visas som dagrubrik.

Kortet öppnar befintlig detaljdialog med det ursprungliga bokningsobjektet. Ingen ändring eller avbokning utförs av själva kortet. Besluts- och granskningsrader under Att godkänna är oförändrade.

216 tester och produktionsbygge inklusive typkontroll godkända. Fyra scoped filer: ny booking-card.tsx samt organization.tsx, workspace-overview.tsx och workspace.css. Databas, API och bokningsregler oförändrade.

Publicerat som build-2026-11-02-017 i befintlig audit/testmiljö, SUCCEEDED / READY. Manuell kontroll: tryck på Träning-rubrik i översikten och på resursernas text i Mina bokningar på mobil öppnade rätt dialog med D-plan och Omklädningsrum 3. Enter öppnade dialogen från bokningskortet. Escape stängde dialogen och återställde fokus till kortet, med focus-visible och solid fokusram. Inga nästlade knappar finns i kortet. Mobilbredd 390 och 320 verifierad utan horisontell överströmning; vid den smalare storleken var dokument- och innehållsbredd båda 305 px. Dator- och mobilbilder granskade. Inga bokningar eller verksamhetsdata ändrades under kontrollen.

Slutlig version: build-2026-11-02-018, SUCCEEDED / READY. Bildkontrollen fångade en gul standardbadge på bekräftade bokningar i översikten. Korrigerat till samma gröna färg som i Mina bokningar, med ett nytt godkänt produktionsbygge. Verifierat efter publicering: bekräftad badge har bakgrund rgb(227, 242, 230) och text rgb(36, 103, 65). Väntande status behåller sina befintliga färgregler. Datorbilden är ersatt med slutlig korrekt version.
