# Planindelning och disposition tills vidare

Publicerad i befintlig audit/testmiljö 1 november 2026. WebTools-version `build-2026-11-01-020`, publicering SUCCEEDED och bygge READY.

## Användning

Under Resurser → Ändra planen → Bokningsbar planindelning väljer resursadministratören "Helplan, halvplan, fjärdedelsplan och ¾-plan" och sparar. Det skapar två lika stora halvplaner, A och B, med två fjärdedelar vardera. Delarna kan sedan döpas om. Inställningen erbjuds för planer utan befintliga delresurser. Befintliga manuella indelningar skrivs inte över.

Vid bokning av huvudresursen visas "Hur stor del av planen?" med helplan, respektive halvplan, fjärdedelar och fyra alternativ för ¾-plan. För ¾-plan anges vilken fjärdedel som lämnas ledig. De tre andra fjärdedelarna bokas atomärt med det befintliga gruppbokningskommandot.

För en extern resurs väljs "Tills vidare – inget slutdatum" under dispositionsperiod. Resursägare och startdatum krävs fortfarande. Dispositionens start, tidszon, veckotider och datumundantag fortsätter gälla, även för underordnade delar.

## Verifiering

- Produktionsbygge och typkontroll godkända. Samtliga 187 automatiska tester godkända.
- Databastest via autentiserade API:er: konfiguration skapar och returnerar sju resurser; ¾-plan och återstående fjärdedel kan bokas samtidigt; överlappande hel- och halvplan stoppas; bokning tio år framåt tillåts utan slutdatum.
- Separata databastester: startdatum ärvs av delresurser, bokning före start stoppas, omvända datum och obehörig konfiguration nekas, dubbel konfiguration nekas och förkortad disposition som skulle ogiltigförklara bokningar stoppas.
- Befintlig helplansbokning behåller sitt skydd efter att sex delar skapats: samtliga sju resurser rapporteras upptagna och delbokning stoppas.
- Alla databastester rullades tillbaka. Ingen verklig plan har delats och inga testresurser finns kvar.
- Publicerat formulär för Konstgräset kontrollerades i webbläsaren. Planindelning och tills vidare valdes enbart som osparad förhandsvisning, därefter Avbryt. Slutdatumfältet doldes korrekt.
- Bokningsformulärets omfattningsval kontrollerades med separat exempeldata. Det var en statisk komponentförhandsvisning; sparandet verifierades separat via databasens API:er.

## Begränsningar

¾-plan gäller enstaka tillfällen. Befintlig återkommande bokning gäller fortfarande en resurs i taget. Inställningen skapar en standardindelning med lika stora halvor och fjärdedelar; namnen behöver motsvara de fysiska delarna på plats. Resurser med befintliga manuella delträd får ingen automatiskt antagen procentindelning.

Migration `20270123090000_booking_pitch_portions_open_disposition.sql` skapades genom migrationsverktyget och ordnades efter befintliga beroenden. Databasens migrationshistorik har samma nummer. Befintliga funktionsbehörigheter, administratörskontroll och versionskontroll behålls.

![Resursägarens inställningar, osparad förhandsvisning](booking_pitch_owner_settings_2026-11-01.jpg)
