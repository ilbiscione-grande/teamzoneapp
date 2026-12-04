# Gemensam ändring av tid och resurser

**Klart och publicerat i audit/testmiljön den 31 oktober 2026.** Den nya åtgärden **Ändra tid och resurser** samlar nya tider, tillägg och borttagningar i en gemensam förhandsvisning och ett atomiskt sparande. Den gäller:

1. Bara detta tillfälle.
2. Detta och följande tillfällen.
3. Hela den kommande serien, även tillfällen före det öppnade tillfället.

Både fristående bokningsserier och återkommande TeamZone-aktiviteter stöds. De tidigare separata åtgärderna finns kvar.

## Beteende

- Fristående bokningar: ange den öppnade resursens nya tid. Övriga resurser i gruppen följer samma ändring av start respektive slut och behåller sina individuella marginaler.
- Aktivitetskopplade bokningar: ange aktivitetens nya tid. Aktiviteten och alla dess aktiva resursbokningar flyttas genom den befintliga aktivitetsfunktionen och bokningssynken. Det kräver behörighet att ändra aktiviteten.
- Vid serieändring följer tiderna seriens lokala tidszon över sommar- och vintertid. Saknade eller dubbla lokala klocktider stoppas.
- Nya resurser får den öppnade ursprungsresursens nya bokningstid för respektive tillfälle, inklusive dess marginaler mot aktiviteten. Andra kvarvarande resurser behåller sina egna marginaler.
- Resursval i en serie ändras där den valda ursprungsresursen fortfarande är bokad. Manuellt ändrade resursval behålls. Tidsändringen omfattar däremot alla tillfällen i vald tidsomfattning, inklusive dessa undantag.
- Aktiviteter utan ursprungsresurs eller utan några resurser flyttas också. Resurser läggs inte automatiskt till där ursprungsresursen saknas.
- Tidigare avbokade eller nekade resurser återbokas inte av en serieändring. Ett uttryckligt tillägg för ett enskilt tillfälle kan skapa en ny bokningspost med bevarad historik.
- Borttagna resurser avbokas; bokningshistorik och aktivitet finns kvar. Även den öppnade ursprungsresursen kan tas bort samtidigt som tid och andra resurser ändras.
- Förhandsvisningen visar aktiviteter, gamla och nya bokningstider, godkännandestatus, tillägg, borttagningar, kvarvarande resurser och undantag.
- Konfliktkontrollen gäller **slutresultatet**. Den räknar bort planerade borttagningar och gamla tider för flyttade bokningar, och kontrollerar alla nya och kvarvarande anspråk mot varandra och andra bokningar. Resursrelationer, dispositionstider och öppettider gäller.
- Hela ändringen sparas tillsammans. Konflikt, ändrade versioner eller saknad behörighet lämnar gamla tider och resurser orörda. Samma kommando kan återförsökas utan dubbla bokningar, aktivitetsflyttar eller aviseringar.
- Flyttade och tillagda resurser följer sina godkännanderegler. Om en kvarvarande resurs redan begärt nytt godkännande skapas inte en extra begäran för samma grupps tillägg.

## Installation och implementation

- Auditdatabas: `hgcshgunvooyudvrcpig`.
- Migration: `20270116090000_booking_combined_changes.sql`.
- Normaliserad MD5: `bcb8f556cbde9df14843c52b171615da`.
- Ny förhandsvisning: `api.preview_booking_change(uuid,text,timestamptz,timestamptz,uuid[],uuid[])`.
- Sparande: befintligt `api.execute_booking_command`, nytt kommando `update_booking`, med exakt förhandsvisad plan och befintlig kommandologg.
- Den privata tidsprojektionen återanvänder den befintliga seriellogiken, utökad till en grupp eller aktivitet. Resursurvalet återanvänder den befintliga resurshanteringen. Befintliga API:er och tabellstruktur behålls.
- Låsordning: serie, aktivitet, sorterade organisationer, bokningsrader. Sparandet tar först bort granskade resurser, flyttar kvarvarande bokningar/aktiviteter och lägger därefter till nya resurser i samma transaktion.
- Interna hjälpfunktioner är privata. Den publika förhandsvisningen kräver autentisering och kontrollerar organisation, bokningsrättigheter och aktivitetsbehörighet.
- Publicering bygger på senast publicerade WebTools-källa, build 2026-10-31-002. Endast kalenderns inkoppling, den nya redigeraren och feltexter lades ovanpå. Parallella webbändringar bevarades.
- Vår publicering **build-2026-10-31-003** är **SUCCEEDED/READY**. Den efterföljande parallella publiceringen **build-2026-10-31-004** är också **SUCCEEDED/READY** och har verifierats behålla de nya bokningsfunktionerna. Publicerade webbpaketet innehåller alla omfattningar och anonym förhandsvisning ger HTTP 401.
- Ett nytt migrationsnummer från parallellt tactics-arbete upptäcktes vid källsynk. Endast vår egen migration och dess kontrollerade registrering numrerades om till 20270116090000; tactics-migrationen ändrades inte.
- Ordinarie Flutter-publicering och Flutter-förhandsversion har inte ändrats. Ingen commit eller pull request har skapats.

## Verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintlig lokal bokningssvit och nya kombinationstester | Godkänd |
| Enskilt tillfälle, detta och följande samt hela serien | Godkänd |
| Fristående bokningar och riktiga aktivitets-API:er | Godkänd |
| Giltig ny tid trots att tillagd resurs är upptagen vid den gamla tiden | Godkänd |
| Konflikt vid slutlig tid stoppar allt och behåller ursprungsbokningarna | Godkänd |
| Konflikter mellan nya/kvarvarande resurser och överordnade/delade resurser | Godkänd |
| Stale plan, ändrade resursrevisioner, behörighet och återförsök | Godkänd |
| Stabil serieidentitet och bevarade manuella resursval | Godkänd |
| Alla aktiviteter flyttas, även resurslösa tillfällen | Godkänd |
| Individuella marginaler, fristående resursgrupper och efterföljande aktivitetssynk | Godkänd |
| Sommartidsövergång samt saknade och dubbla klocktider | Godkänd |
| Godkännanden, resursaviseringar och aktivitets-outbox | Godkänd |
| PostgreSQL 17.6: samtidiga konflikter, två skrivare, avbokning och aktivitetsändring i båda ordningar | Godkänd |
| Riktiga audit-API:er i återställd transaktion, före och efter installation | Godkänd |
| Typkontroll och produktionsbygge | Godkänd |
| Anonym förhandsvisning samt direkt klientåtkomst till privata hjälpfunktioner | Nekas |
| Säkerhetsrådgivare | Inga nya varningskategorier |

De tidigare varningarna om [extension i public-schemat](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public) och [skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) är oförändrade. Databasfunktionernas rättigheter följer [Supabases funktionsdokumentation](https://supabase.com/docs/guides/database/functions).

## Manuellt sparande i alla tre omfattningar

En privat tillfällig organisation användes med fyra söndagar 8–29 november, ursprungligen 18–19. Tillfället 15 november hade en alternativ plan. En separat tillfällig konflikt bokades enbart för att kontrollera att en tidig konflikt stoppar helserieändringen.

**Ett tillfälle, 22 november:** planen flyttades till 19–20, omklädningsrum lades till på den nya tiden och minibussen avbokades. En enda bekräftelse sparade allt. Databasen bekräftade tiden, tillägget och avbokningen.

![Ett tillfälle: ny tid, nytt omklädningsrum och borttagen minibuss](booking_combined_single_2026-10-31.jpg)

**Detta och följande, från 22 november:** tiden flyttades ytterligare en timme. Kamera lades till 22 och 29 november och omklädningsrummet togs bort där det fanns. Tillfället 22 november blev 20–21, medan 29 november blev 19–20; deras tidigare tidsavvikelse bevarades. Tidigare tillfällen var orörda.

![Detta och följande: individuella tider bevaras och resurser ändras tillsammans](booking_combined_forward_2026-10-31.jpg)

**Hela serien, öppnad från 29 november:** tiden flyttades en timme för samtliga kommande tillfällen, planen togs bort där den fortfarande var bokad och omklädningsrum skulle läggas till. Den separata testbokningen 8 november blockerade hela ändringen. Ingen bekräftelse erbjöds och gamla bokningar låg kvar.

![Konflikt vid ett tidigare serietillfälle stoppar hela ändringen](booking_combined_conflict_2026-10-31.jpg)

Efter avbokning av enbart testkonflikten förhandsvisades ändringen igen och sparades. Resultatet verifierades direkt i databasen:

| Tillfälle | Aktiva resurser efter helserieändringen | Tid |
| --- | --- | --- |
| 8 november | Minibuss och omklädningsrum | 19–20 |
| 15 november | Alternativ plan och minibuss, manuellt resursval bevarat | 19–20 |
| 22 november | Kamera; tidigare avbokat omklädningsrum återbokades inte | 21–22 |
| 29 november | Kamera, minibuss och omklädningsrum | 20–21 |

Det tillagda omklädningsrummet visade därefter rätt ny tid, tre gemensamma resurser och samma serie med fyra kommande tillfällen, även sedan ursprungsplanen tagits bort.

![Sparat resultat: ny tid, rätt resurser och samma serie](booking_combined_saved_2026-10-31.jpg)

Aktivitetsserier verifierades genom riktiga audit-API:er och samtidighetstester; den manuella webbläsarkontrollen avsåg fristående bokningsserier.

## Städning

Audit-API-testerna återställdes helt. Deras tillfälliga aktivitets-, historik-, aviserings- och outboxposter blev inte bestående eller tillgängliga för utskicksarbetare.

Efter gränssnittstestet togs endast den privata testorganisationen bort, med fem resurser, en serie och fjorton boknings-/historikposter. Fem testkommandon och testorganisationens bokningshistorik städades också. Städningen krävde exakta test-id:n, förväntade antal, statusar och sluttider innan något togs bort. Inga aviseringar skickades från gränssnittstestet, eftersom aktören själv ägde bokningarna i den privata organisationen. Den lokala PostgreSQL-testcontainern är borttagen.

Slutkontrollen visar **11 resurser, 8 bokningar, 256 aktiviteter, 0 fristående bokningsserier, 0 testorganisationer och 0 kvarvarande testhistorikrader**, samma verksamhetsantal som före verifieringen. Befintliga verksamhetsbokningar och aktiviteter ändrades inte. Webbläsaren har återgått till den ordinarie bokningsorganisationen.

## Gränser

Ändringen hanterar redan skapade framtida tillfällen. Den skriver inte om återkomstmallar och skapar inte nya serietillfällen. Resurstillägg och borttagningar gäller samma organisation och högst tio aktiva resurser per bokningstillfälle. Tvetydiga aktivitetsbokningar med flera separata bokningar av samma ursprungsresurs stoppas. Tidigare, pågående, avbokade och arkiverade aktiviteter flyttas inte av serieändringar. Om en annan, redan pågående kopplad resursbokning skulle behöva flyttas till en otillåten tid stoppas hela ändringen.
