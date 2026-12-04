# Lägg till och ta bort resurser – alla tre omfattningar

**Klart och publicerat i audit/testmiljön den 31 oktober 2026.** Under **Hantera resurser** kan man nu lägga till och ta bort resurser tillsammans för:

1. Bara detta tillfälle.
2. Detta och följande tillfällen.
3. Hela den kommande serien, även före det öppnade tillfället.

Serieomfattningarna finns för både fristående bokningsserier och resursbokningar kopplade till återkommande aktiviteter.

## Beteende

- Förhandsvisningen visar per tillfälle vad som **läggs till**, **tas bort** och **behålls**, med tider och godkännandestatus.
- Nya resurser får det öppnade tillfällets bokningstid, respektive motsvarande tillfälles bokningstid i en serie. Befintliga resursers individuella tider behålls.
- Resursändringar i serier tillämpas där den valda ursprungsresursen fortfarande är bokad. Andra manuella resursval lämnas kvar och visas separat.
- Redan bokade resurser läggs inte till en gång till. Resurser som tidigare avbokats eller nekats i ett tillfälle återbokas inte automatiskt av en serieändring. Ett uttryckligt tillägg för just ett tillfälle kan återboka resursen med en ny bokningspost; historiken finns kvar.
- Borttagning av en resurs avbokar resursbokningen och frigör dess anspråk. Den raderar inte historik eller aktivitet. Om sista resursen tas bort från en aktivitet är själva aktiviteten kvar.
- Pågående och tidigare resursbokningar kan inte tas bort här. Aktiviteter som är pågående, passerade, avbokade eller arkiverade tas inte med i serieändringen.
- Den nya resursens godkännandekrav gäller. Vid behov skapas en begäran om godkännande. Berörda bokare får en sammanfattande avisering när någon annan ändrar resurserna.
- Varje bokningstillfälle kan ha högst tio aktiva resurser. Resurserna måste tillhöra samma organisation. Alla befintliga resurstyper kan väljas.
- Hela ändringen sparas i en transaktion. Konflikt, ändrade versioner eller saknad behörighet stoppar både tillägg och borttagningar. Befintliga resurser släpps inte om ändringen misslyckas.

## Datamodell och återanvändning

Flera resursbokningar kan nu dela ett beständigt ordningsnummer i samma fristående serie. Aktiva bokningar är unika per **serie, tillfälle och resurs**. Avbokad historik kan finnas kvar när samma resurs bokas igen.

Tillagda resurser får samma serie-id och ordningsnummer samt en gemensam bokningsgrupp för tillfället. Därmed fungerar de befintliga kommandona för **serieflytt, godkännande och avbokning** även för tillagda resurser – också när den ursprungliga resursen tagits bort. Antalet återstående tillfällen räknas som unika tillfällen, inte som antalet resursbokningar.

Aktivitetskopplingar och individuella tidsmarginaler behålls. Senare aktivitetsflytt eller avbokning hanteras av den befintliga synken. Seriegrundens återkomstregel och ursprungliga grundresurs ändras inte; detta steg hanterar redan skapade tillfällen.

## Installation

- Auditdatabas: `hgcshgunvooyudvrcpig`.
- Migration: `20270112090000_booking_resource_sets.sql`, installerad atomiskt tillsammans med migrationsregistreringen och omladdning av API-schemat.
- Kontrollerad normaliserad MD5 för installerad migration: `2d029f4956f21f85473fb82bf93e4a05`.
- Ny förhandsvisning: `api.preview_booking_resources(uuid,text,uuid[],uuid[])`.
- Sparande: befintligt `api.execute_booking_command`, kommando `update_booking_resources`, med exakt bekräftad plan och befintligt skydd mot dubbla ändringar vid återförsök.
- WebTools: **build-2026-10-31-001**, rollout **SUCCEEDED**, build **READY**.
- Senast publicerade WebTools-källa, build 2026-10-30-023, användes. Endast kalenderns inkoppling, den nya resurshanteraren, bokningsfeltexter och aviseringsrubriken lades ovanpå. Parallellt arbete bevarades.
- Ordinarie Flutter-publicering och befintlig Flutter-förhandsversion är oförändrade. Ingen commit eller pull request har skapats.

## Automatiserad verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintlig lokal bokningssvit och nya resursmängdstester | Godkänd |
| Enskilt tillfälle, detta och följande samt hela serien | Godkänd |
| Både fristående serier och återkommande aktiviteter | Godkänd |
| Konflikt vid tidigare tillfälle behåller samtliga gamla bokningar | Godkänd |
| Konflikter mellan nya resurser, mot kvarvarande resurser och mellan hel-/delplan | Godkänd |
| Planerad borttagning av en egen överordnad resurs tillåter tillägg av en delresurs | Godkänd |
| Gräns på tio resurser, felaktiga val, behörighet och ändrade versioner | Godkänd |
| Inga dubbla bokningar, begäranden eller sammanfattande aviseringar vid återförsök | Godkänd |
| Bevarade manuella resursval och avbokningar; uttrycklig återbokning av ett tillfälle | Godkänd |
| Beständigt serieordningsnummer och korrekt antal återstående tillfällen | Godkänd |
| Befintlig serieflytt, godkännande och avbokning omfattar tillagda resurser | Godkänd |
| Ursprunglig resurs kan tas bort medan andra resurser ligger kvar i serien | Godkänd |
| Befintliga resursers individuella marginaler och senare aktivitetssynk | Godkänd |
| Samtidiga bokningar, två skrivare, serieavbokning och aktivitetsflytt i PostgreSQL 17.6 | Godkänd |
| Riktiga audit-API:er och aviserings-outbox i återställd transaktion, före och efter installation | Godkänd |
| Typkontroll och produktionsbygge | Godkänd |
| Publicerade serieomfattningar och nya aviseringstypen i webbpaketet | Godkänd |
| Anonym förhandsvisning och direkt klientanrop till intern sparfunktion | Nekas: HTTP 401 respektive saknad EXECUTE |
| Säkerhetsrådgivare | Inga nya varningskategorier |

Audit-API-testerna återställdes helt. Tillfälliga aviserings- och outboxposter blev inte synliga för utskicksarbetare. Den lokala PostgreSQL-testcontainern är borttagen. Tidigare varningar om [extension i public-schemat](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public) och [skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) är oförändrade.

## Alla tre omfattningar sparades i publicerat gränssnitt

En privat tillfällig serie med fyra söndagar 8–29 november användes. Den 15 november hade redan ett annat manuellt resursval. Övriga tillfällen började med plan och minibuss.

**Ett tillfälle, 22 november:** kamera lades till, minibuss togs bort och planen behölls. Tiderna 18–19 ändrades inte. Ändringen sparades och databaskontrollerades.

![Ett tillfälle: lägg till, ta bort och behåll](booking_resource_sets_single_2026-10-31.jpg)

**Detta och följande, 22 och 29 november:** omklädningsrum lades till vid båda tillfällena. Kameran togs bort 22 november där den var bokad. Minibussen 29 november och tidigare tillfällen behölls. Ändringen sparades och verifierades.

![Detta och följande: resurser och datum visas separat](booking_resource_sets_forward_2026-10-31.jpg)

**Hela serien, öppnad från 29 november:** planen skulle tas bort där den fortfarande var bokad och kamera läggas till. Den 15 november hoppades över eftersom den hade en annan resurs. Den tidigare avbokade kameran 22 november lämnades utan ny bokning.

En separat testbokning av kameran 8 november blockerade hela ändringen. Förhandsvisningen visade konflikten och erbjöd ingen bekräftelse.

![Tidig konflikt blockerar hela ändringen](booking_resource_sets_conflict_2026-10-31.jpg)

Efter avbokning av enbart testkonflikten sparades fem ändringar tillsammans: tre borttagningar av planen och två kameratillägg. Omklädningsrum och kvarvarande minibussar behölls. Databaskontrollen bekräftade att alla tider var oförändrade och att tidigare undantag bevarats.

![Hela serien: tidigare avbokning återbokas inte](booking_resource_sets_all_2026-10-31.jpg)

Det tillagda omklädningsrummet öppnades därefter som en egen resursbokning. Det hade rätt grupp och samma serie med **fyra kommande tillfällen**, även sedan den ursprungliga planen tagits bort.

![Tillagda resurser behåller grupp och serie](booking_resource_sets_saved_2026-10-31.jpg)

## Städning och gränser

Testorganisationen med fem resurser, en serie och tretton boknings-/historikposter är borttagen efter kontroller av exakta test-id:n, förväntade statusar, bevarade undantag och oförändrade tider. Fem testkommandoposter och organisationens testhistorik är också borttagna. Inga aviseringar skickades från webbläsartestet, eftersom aktören själv ägde bokningarna i en privat organisation.

Slutkontrollen visar **11 resurser, 8 bokningar, 256 aktiviteter, 0 fristående bokningsserier och 0 testorganisationer**, samma verksamhetsantal som före testet. Befintliga verksamhetsbokningar och aktiviteter ändrades inte.

Aktivitetsserier verifierades genom riktiga API:er och samtidighetstester; den manuella webbläsarkontrollen avsåg fristående serier. En återkommande aktivitet med flera separata bokningar av samma ursprungsresurs stoppas som tvetydig och hanteras per bokning. Ändringar över organisationsgränser och automatisk generering av nya serietillfällen ingår inte.
