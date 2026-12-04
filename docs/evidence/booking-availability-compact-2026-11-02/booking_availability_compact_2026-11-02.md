# Tydligare och kompaktare resursöversikt

Tillgänglighetsvyn använder samma korta namn för planomfattning som bokningslistorna, baserat på resursägarens konfiguration. Halv- och fjärdedelsplaner behöver därmed inte upprepa hela föräldrahierarkin i namnet. Övriga och äldre resursträd behåller sin befintliga sökväg.

Datum, tid, kontrollknapp, tillgänglighetsstatus och bokningsknapp ligger kvar direkt i vyn. Tidszonsförklaringar och relationsregler finns under Om tider och bokning. Ägaruppgifter, dispositionsperiod, veckotider och undantag finns i respektive resurs utfällbara Info och bokningstider. Godkännandekrav och eventuell spärrande resurs visas direkt.

Sökning är alltid framme. Resurstyp öppnas med Filter på mobil, med synligt antal och typ i resultattexten när ett val är aktivt. På dator visas typvalet direkt. Visa bara lediga resurser fungerar som tidigare. Resurskortens layout anpassas till mobil med läsbara rader och minst 44 px bokningsknapp.

216 befintliga tester och produktionsbygge inklusive typkontroll godkända. Två ändrade filer: resource-overview.tsx och workspace.css. Tillgänglighetskontroll, responsordning/invalidering, tidsvalidering, bokningsflöde, API, databas och beroenden oförändrade.

Före ändring vid mobiltest 390 × 844: formuläret är 344 px högt, resursfiltren 151 px och resurslistan börjar vid 1167 px. Standardval för kontrollen: 3 november 2026 18:00–19:30 i Europe/Stockholm.

Publicerat som build-2026-11-02-023 i befintlig audit/testmiljö, SUCCEEDED / READY. Efter ändringen är formuläret 228 px högt, resursfiltren 70 px och listan börjar vid 907 px före kontroll, cirka 260 px högre upp.

Manuell kontroll av befintliga resurser: ingen bokningsknapp före kontroll. Tillgänglighetskontrollen för 3 november 18:00–19:30 gav 17 lediga resurser, noll upptagna, noll utanför tider och noll okända. Hel-, halv- och fjärdedelsbenämningar visades korrekt. Om tider och bokning visade tidszon och relationsförklaring. Konstgräsets resursinformation visade Eksjö Kommun och dispositionsperioden 2026-01-01–2026-12-31.

Boka Fjärdedelsplan A2 öppnade formuläret med just den resursen, 3 november, 18:00–19:30. Formuläret avbröts. En tidsändring via tidsfältets tangentbordskontroll återställde samtliga resurser till unknown/Inte bekräftad och tog bort alla 17 bokningsknappar; en ny kontroll krävdes. Vyn återställdes och ursprungstiden kontrollerades igen.

Verifierat öppning av mobilfilter med Enter, Plan-val, korrekt filterantal, bevarat val vid återöppning, sökning efter D-plan, bara lediga och Rensa tillgänglighetsurval som återställde sökning, typ och kryssruta. Datorvyn visade typvalet direkt. Vid mobilbredd 320 var innehålls- och dokumentbredd båda 305 px; filter- och bokningsknapp var 44 px höga. Mobil- och datorbilder granskade. Inga bokningar eller verksamhetsdata skapades eller ändrades.
