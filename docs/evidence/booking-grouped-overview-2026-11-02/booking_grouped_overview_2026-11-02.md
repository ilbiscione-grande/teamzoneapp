# Gemensamma resurser samlas i bokningsöversikten

Datum: 2 november 2026.

Kommande bokningar visas nu som gemensamma rader när flera resurser har bokats tillsammans för samma tillfälle. En bokning av plan och omklädningsrum tar därmed en rad i stället för två. Antal resurser och de berörda resurserna framgår i raden.

- Grupperingen kräver gemensamt grupp-ID och samma tid, status, serie, rubrik, anteckningar, lag, aktivitet och behörigheter.
- Olika statusar, olika tider och separata serietillfällen hålls isär. Orelaterade bokningar med samma rubrik slås inte ihop.
- En ¾-plansbokning kan visas med en samlad planomfattning i stället för tre separata fjärdedelsrader.
- Identiska API-rader räknas inte flera gånger.
- Öppna bokning använder en riktig bokningsrad från gruppen och den befintliga detaljdialogen, där Bokat tillsammans visar gemensamma resurser.
- Gränsen på sex kommande bokningar tillämpas efter grupperingen.

Verifierat automatiskt: produktionsbygge inklusive typkontroll och 212 tester. Fem nya kontroller omfattar plan och omklädningsrum, separata bokningar och serietillfällen, skillnader i tid/status/aktivitet/anteckning/behörighet, dubletter och ¾-plan.

Ändringen omfattar översiktskomponenten, dess befintliga hjälpare och tester. Databas, API, bokningsregler och paketberoenden har inte ändrats.

Publicerat i befintlig audit/testmiljö: build-2026-11-02-012, SUCCEEDED / READY.

Manuell kontroll efter publicering: översiktens fyra resursrader blev tre bokningsrader. Träning den 5 november 17:30–19:00 visar D-plan och Omklädningsrum 3 tillsammans samt ”2 resurser”. Öppning av raden visar båda resurserna under Bokat tillsammans. De två fristående fjärdedelsbokningarna ligger kvar separat. Kontrollerat på dator och mobil; mobilens dokumentbredd och innehållsbredd var båda 375 px, utan horisontell överströmning. Inga verksamhetsdata ändrades under kontrollen.
