# Fysiska planer och omfattning i kalendern

Publicerad 1 november 2026 som `build-2026-11-01-024`. Publicering SUCCEEDED, bygge READY.

Dagkalendern visar en kolumn per fysisk plan. Underordnade planresurser, även fjärdedelar under en halvplan, samlas under den överordnade planen. Andra resurstyper behåller egna kolumner. Sökning efter en plandel visar dess fysiska plans kolumn.

Veckokalenderns enskilda resursval listar fysiska planer utan separata halv- och fjärdedelsval. Valet Alla planer och plandelar finns kvar och visar samma bokningskort under veckodagarna.

Kort visar omfattningen, exempelvis Helplan, ½ plan · Halvplan A eller ¾ plan · utom Fjärdedelsplan B2. En liten skiss visar vilka fjärdedelar som ingår när resursägaren har konfigurerat standardindelningen. Äldre manuella delträd får namn på delarna utan antagna procenttal.

Delar i samma bokningsgrupp, på samma fysiska plan och med samma tid, status, rubrik, lag, aktivitet och handlingsbehörigheter samlas till ett kort. Därmed blir en vanlig ¾-bokning ett sammanhängande kort. Separata bokningar eller delbokningar med olika status förblir separata. Delar på andra fysiska planer eller andra resurstyper slås inte ihop.

Samtidiga kort visas sida vid sida. Klick öppnar bokningens befintliga detaljvy och grupphantering. Befintliga tidsintervall, nedtoning av filtrerade bokningar och anpassningen till skärmhöjden behålls.

Verifiering:

- Produktionsbygge och typkontroll godkända; samtliga 194 tester godkända.
- Nya tester täcker fysisk gruppering, nästlade delar, en ¾-bokning med tre delar, kvarvarande fjärdedel, separat omklädningsrum, olika tider/status/aktiviteter och ofullständiga eller ändrade indelningar.
- Den verkliga kalenderkomponenten kontrollerades med exempeldata: tre fysiska dagkolumner, fyra dagkort och tre plankort i veckan. ¾-bokningen visas som ett kort bredvid en separat fjärdedelsbokning i samma kolumn.
- Ingen databasstruktur, resurs eller bokning ändras av den här uppdateringen. Konfliktskyddet arbetar fortsatt med de underliggande delresurserna.
- Publicerad dagvy verifierad: 17 resurser blir 11 fysiska resurskolumner, med en enda kolumn för Konstgräset. Bokningskortet för D-plan visar Helplan och öppnar rätt detaljer, inklusive de resurser som bokats tillsammans.
- Publicerad veckovy verifierad: resursvalet innehåller de fyra fysiska planerna utan separata halv- eller fjärdedelsval; Alla planer och plandelar fungerar fortfarande.

![Publicerad dagvy](booking_physical_pitches_2026-11-01.jpg)

![Separat exempeldata med gemensam plankolumn](booking_physical_pitch_example_2026-11-01.jpg)
