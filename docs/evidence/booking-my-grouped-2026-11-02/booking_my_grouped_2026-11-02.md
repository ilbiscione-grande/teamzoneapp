# Gemensamma bokningar i Mina bokningar

Mina bokningar visar resurser som bokats tillsammans på en gemensam rad, med samlat resursnamn och antal resurser. Sökningen söker över hela gruppen: ett träffat omklädningsrum behåller den tillhörande planen i resultatet. Statusantal och resultatantal räknar de visade bokningarna, inte enskilda resursrader.

Grupperingen återanvänder översiktens kontroll av grupp-ID, tid, status, serie, lag, aktivitet, anteckningar och behörigheter. Olika tillfällen och statusar hålls isär. Endast egna, aktiva och pågående eller kommande bokningar inom vald period visas. Befintlig detaljdialog används för granskning och ändringar.

Verifierat automatiskt: 214 godkända tester samt produktionsbygge med typkontroll. Nya kontroller omfattar sökning på en gruppmedlem, sökord över flera resurser, bevarad full grupp, källobjekt, status, ägarskap, period och separata tillfällen.

Tre ändrade filer: organization.tsx, my-bookings.ts och my-bookings.test.ts. Inga ändringar av databas, API, bokningsregler eller beroenden.

Publicerat: build-2026-11-02-013 i befintlig audit/testmiljö, SUCCEEDED / READY. Manuell kontroll visade tre bokningar i stället för fyra resursrader. Träning den 5 november 17:30–19:00 samlar D-plan och Omklädningsrum 3 och visar två resurser. Sökning på omklädningsrum gav en komplett bokning; öppning visade båda resurserna under Bokat tillsammans. Statusfiltret väntande gav noll träffar, i enlighet med statusantalet. Rensa urval återställde alla tre bokningar. Dator- och mobilbilder granskade; mobilens innehållsbredd och dokumentbredd var båda 375 px. Inga verksamhetsdata ändrades under kontrollen.
