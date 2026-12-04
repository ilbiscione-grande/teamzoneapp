# Samlad granskning av bokningsserier

Datum: 2 november 2026.

Under förhandsvisningen finns nu **Granska alla … tillfällen**. Listan är hopfälld tills användaren väljer att granska hela serien.

- Varje tillfälle visar datum med år, faktisk start- och sluttid, resurs eller planomfattning och status.
- Filter visar alla tillfällen, bokningsbara tillfällen, tillfällen som hoppas över eller datum med egna val. Antalet visas i respektive filter.
- Datumvisa alternativ visar den valda tiden och omfattningen. Om starttiden har ändrats visas också den ursprungliga starttiden.
- Status är uttryckligen preliminär: Kan bokas, Skickas för godkännande eller Hoppas över. Inget markeras som redan bokat.
- Listan har begränsad höjd, går att rulla med tangentbord och fungerar med långa resursnamn på mobil.

Ändringen omfattar två visningskomponenter. Databas, API, bokningsregler och paketberoenden har inte ändrats.

Verifierat: produktionsbygge inklusive typkontroll, 199 befintliga tester samt en komponentkontroll av 13 tillfällen, filterantal, egna datumval, årsskifte, ursprunglig tid, väntande godkännande och tom förhandsvisning.

Publicering: `build-2026-11-02-005`, SUCCEEDED/READY i audit/test.

Manuellt verifierat i den inloggade vyn utan att spara bokningar:

- Alla 13 tillfällen visas; filtren ger 8 bokningsbara, 5 överhoppade och 0 egna datumval före ändring.
- Ett tomt filter visar ett begripligt meddelande.
- Efter val av 19:30–21:00 för 2 november uppdateras antalen till 9 bokningsbara, 4 överhoppade och 1 eget val.
- Filtret Egna val visar rätt datum, ny tid och ursprunglig starttid 18:00.
- Hela listan innehåller fortfarande 13 tillfällen; nästa vecka står kvar på 18:00–19:30.
- Vid 390 px bredd har varken dialogen eller listan horisontell överströmning.
- Utkastet avbröts och kontrollfliken stängdes. Användarens flikar lämnades kvar och skärmstorleken återställdes.
