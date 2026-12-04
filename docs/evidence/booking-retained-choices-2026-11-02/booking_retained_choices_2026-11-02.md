# Behåll egna datumval när bokningsuppgifter ändras

Datum: 2 november 2026.

När rubrik, anteckning eller lag ändras i en ännu osparad bokningsserie behålls de egna datumvalen. Förhandsvisningen behöver däremot hämtas igen, så att tillgänglighet, lagbehörighet och godkännande kontrolleras med de uppdaterade uppgifterna.

En ruta visar att datumvalen finns kvar och hänvisar till Visa tillfällen. Knappen Ta bort alla egna datumval ger ett uttryckligt sätt att rensa dem.

Ändringar av själva upplägget – resurser, omfattning, datumintervall, veckodagar, intervall eller ordinarie tider – återställer datumvalen, eftersom de hör till det tidigare upplägget.

Ändringen omfattar en formulärkomponent. Databas, API, bokningsregler och paketberoenden har inte ändrats.

Automatisk verifiering: produktionsbygge inklusive typkontroll samt alla 199 befintliga tester godkända.

Publicerad i audit/test som `build-2026-11-02-006`, SUCCEEDED/READY.

Manuell verifiering i den inloggade vyn, utan att spara bokningar:

- Ett datum i en ¾-plansserie ändrades från 18:00–19:30 till 19:30–21:00.
- Efter ändrad rubrik visades rutan Behållna datumval och endast Visa tillfällen erbjöds. Ny granskning behöll rätt datum och tid; 9 av 13 tillfällen var fortfarande bokningsbara.
- Ändrad anteckning och byte från egen bokning till laget F2013 behöll också datumvalet efter ny granskning.
- Uttrycklig rensning tog bort datumvalet; ny granskning återgick till 8 av 13 bokningsbara tillfällen.
- Efter ett nytt datumval och byte från ¾-plan till Halvplan A visade granskningen Egna val (0), utan gamla undantag.
- Testutkastet avbröts, kontrollfliken stängdes och skärmstorleken återställdes. Befintliga verksamhetsdata lämnades orörda.
