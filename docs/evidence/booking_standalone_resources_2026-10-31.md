# Fristående bokningar, externa resurser och tillgänglighet

## Leverans

1. **Fristående bokning och senare aktivitetskoppling.** Befintligt stöd för att boka utan lag eller aktivitet har återanvänts och förklaras i bokningsformuläret. Kommande bokningar kan kopplas till en aktivitet via **Koppla till aktivitet** i bokningsdetaljerna. En förhandsvisning visar aktiviteten och berörda resurser. Alla aktiva resurser i samma bokningsgrupp kopplas tillsammans. Tider, godkännandestatus och serieidentitet behålls. För en serie gäller kopplingen bara det valda tillfället. Efter koppling används det befintliga stödet för atomär flytt och avbokning från aktiviteten.

2. **Externt disponerade resurser.** Befintliga fält för ägande, resursägare, dispositionsperiod, tidszon, veckotider och datumundantag återanvänds. De visas nu tillsammans med egna resurser i den nya tillgänglighetsvyn. Delresurser omfattas även av överordnade resursers tider. Resursadministrationen hanterar fortsatt dessa inställningar.

3. **Samlad resursvy.** Fliken **Tillgänglighet** visar resurser i ordning från överordnad resurs till underdelar, även över flera nivåer och resurstyper. Ett valt datum och tidsintervall kontrolleras med befintligt server-API. Vyn visar ledigt, upptaget, inaktivt eller utanför bokningsbara tider samt vilken resursdel som spärrar bokningen. Lediga resurser kan bokas direkt från vyn. Varje rad bedöms för sig; överordnad och underordnad del får inte bokas samtidigt.

## Skydd vid aktivitetskoppling

- Kräver befintlig rätt att hantera bokningen, boka för laget och hantera aktiviteten i den kopplade klubben.
- Bara framtida, aktiva bokningar utan tidigare aktivitetskoppling kan kopplas.
- Alla berörda bokningar låses och granskas tillsammans med aktiviteten. Om förhandsvisningen blivit gammal stoppas hela ändringen.
- En aktivitet som redan har en aktiv bokning av samma resurs avvisas.
- Befintliga kommando-ID:n återanvänds vid osäkra nätverkssvar. Samma försök ändrar inte bokningarna en gång till.
- Ändringen journalförs av befintlig bokningshistorik. Inga nya rättigheter eller autentiseringsinställningar införs.

## Verifiering

- WebTools typkontroll och produktionsbygge passerar. Den lokala publiceringskontrollen använde webpack eftersom Turbopack inte följer den lokala beroendelänken utanför projektroten.
- 16 klienttester för bokningskommandon, resursträd och befintliga bokningsfunktioner passerar.
- Hela den lokala databassviten passerar, inklusive externa perioder, veckotider, datumundantag, resursrelationer, konflikter, serier och aktivitetssynk.
- Nytt test verifierar behörigheter, gruppkoppling, gammal förhandsvisning, oförändrade tider/godkännanden, upprepat kommando, bevarade marginaler vid flytt och avbokning från aktiviteten.
- Fullständig auditdatabas verifierad före och efter installation med återställda transaktioner: fristående grupp → aktivitet → flytt med marginaler, extern dispositionsperiod och konflikter i helplan/halvplan/kvartsplan.
- Efter dessa tester finns fortfarande 11 resurser, 8 bokningar och 256 aktiviteter.
- Anonym åtkomst till kopplingsförhandsvisning och bokningskommandon är spärrad.
- Säkerhetsrådgivarens resultat är oförändrat: 136 informationsposter om RLS-tabeller utan policyer och två tidigare varningar. De tidigare varningarna gäller [pg_net i public](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public) och [lösenordsskydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).

## Migration och samtidiga ändringar

Ny migration: `20270121090000_booking_standalone_activity_link.sql`. Supabase-verktyget gav först posten nummer `20261031163829`. Efter användarens uttryckliga godkännande ändrades endast den nya historikpostens nummer för att följa projektets befintliga migrationsordning.

Publiceringspaketet bygger vidare på WebTools build-010 och bevarar samtliga samtidiga taktikändringar. Bokningsändringarna har också sparats med kontroll av befintligt innehåll i originalprojektet.

## Avgränsning av manuell verifiering

Extra bestående testresurser för en webbläsarkontroll nekades av automatisk godkännandegranskning eftersom testet inte innehöll städning i samma transaktion. Inga sådana testdata skapades. Sparandet av aktivitetskopplingen är verifierat via API/databastester med rollback; manuell kontroll använder befintliga resurser utan att ändra verkliga bokningar.

## Publicering och inloggad slutkontroll

WebTools-publicering `build-2026-10-31-011` är slutförd och verifierad på [bokningshanterarens audit/testadress](https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar/6e4c5713-b69b-48ab-afd1-9c09113a9375).

- Den publicerade sidan innehåller de nya kopplings- och tillgänglighetskomponenterna. Anonymt API-anrop nekas med HTTP 401.
- Inloggad kontroll av 31 oktober kl. 10:00–11:30 visar minibussen upptagen 07:00–14:15 och kameran upptagen 10:00–11:15, medan övriga resurser är lediga.
- Ändring av tid med tangentbord tömmer tidigare resultat och en ny kontroll ger uppdaterad tillgänglighet.
- En ledig resurs öppnar bokningsformuläret med rätt datum och tider, **Inget lag, en egen bokning** och information om senare aktivitetskoppling. Utkastet avbröts utan att bokas.
- Mobilvy på 390 × 844 kontrollerad: formulär och resurskort ryms utan horisontellt sidöverflöde. Normal fönsterstorlek återställd.
- Ingen Flutter-publicering gjordes i detta steg. Den redan publicerade TeamZone-appen använder fortsatt samma boknings- och aktivitetssynk.

Bevis: `booking_standalone_http_2026-10-31.json`, `booking_standalone_availability_2026-10-31.jpg`, `booking_standalone_form_2026-10-31.jpg` och `booking_standalone_mobile_2026-10-31.jpg`.
