# Seriegrund och framtida tillfällen

Booking Manager har nu en uttryckligen aktiverad seriegrund för **fristående bokningsserier och återkommande TeamZone-aktiviteter**. Seriegrunden anger tider, resurser, återkomstregel och slutdatum för nya tillfällen. Befintliga serier börjar inte genereras automatiskt vid installationen.

## Användning

Öppna en återkommande bokning och välj **Seriegrund och framtida tillfällen**. Ange första nya datum, slutdatum, tider och resurser. Välj daglig, veckovis eller månadsvis upprepning, intervall och eventuella veckodagar. Förhandsvisa och bekräfta.

Den nya fliken **Serier** visar sparade seriegrunder, status och blockerade tillfällen. Där kan automatiken pausas, återupptas eller göra ett uttryckligt nytt försök med blockerade tillfällen. En paus släpper inte befintliga bokningar.

- Automatiken skapar tillfällen **90 dagar framåt**, till valt slutdatum. Senare tillfällen ligger som väntande poster. En privat bakgrundskontroll går varje minut och behandlar en serie per transaktion; vid många serier sker behandlingen i turordning.
- Varje tillfälle skapas med alla valda resurser, eller blockeras helt. För en aktivitet omfattar transaktionen både aktiviteten och samtliga resurser. Ingen halvfärdig aktivitet eller delbokning blir kvar.
- Förhandsvisningen visar lediga tillfällen, konflikter och vilka datum som väntar utanför horisonten. Tillgänglighet kontrolleras på nytt vid själva genereringen. En förhandsvisning reserverar inte resurser utanför horisonten.
- En konflikt blockerar det enskilda nya tillfället. Andra lediga tillfällen kan skapas när planen aktiveras. Blockerade tillfällen provas igen först på uttrycklig begäran; de återbokas inte oväntat av automatiken.
- Resursrelationer, dispositionsrätt, öppettider, behörighet och godkännandekrav gäller även automatiskt skapade bokningar. Resursers individuella start- och slutmarginaler bevaras. Ett tillfälle kan ha högst tio resurser; en aktivitet kan även planeras utan resurser.
- Månadsregler utgår från det ursprungliga datumet och begränsas till månadens sista dag, så 31 januari kan följas av 28/29 februari och därefter 31 mars. Lokala tider bevaras över sommar- och vintertid. Saknade eller dubbla lokala klocktider blockeras.

## Ändringar och undantag

Redan skapade tillfällen byggs aldrig om av generatorn. Varje nytt tillfälle får en beständig post med koppling till sin bokningsgrupp och eventuell aktivitet. En manuell flytt eller avbokning gör inte posten väntande igen. Avbokade resurser och aktiviteter återskapas därför inte vid nästa körning.

När seriegrunden redigeras ändras endast ännu inte skapade tillfällen. Redan skapade poster och passerade undantag behålls. Nya datum måste ligga efter redan materialiserade tillfällen, inklusive deras beständiga ursprungliga tillfällen.

**Ändra tid och resurser** uppdaterar också seriegrunden vid ändring av detta och följande eller hela serien. Förhandsvisningen visar konsekvenser för väntande tillfällen, framtida resurser och eventuella framtida konflikter. Samma bekräftelse sparar befintliga bokningar och seriegrunden atomiskt. Manuella resursval i redan skapade tillfällen behålls enligt den tidigare undantagslogiken. Om alla resurser tas bort från en fristående serie pausas dess automatik; en aktivitet kan fortsätta utan resurser.

Äldre separata vägar för massändring och aktivitetsseriers massredigering stoppar ändringen när en seriegrund finns och hänvisar till den gemensamma åtgärden. Detta förhindrar att redan skapade och framtida tillfällen får olika inställningar. Enstaka manuella ändringar är fortsatt tillåtna. För serier utan seriegrund fungerar äldre flöden som tidigare.

Avbokning av hela den fristående bokningsserien pausar även dess seriegrund. Enskilda avbokningar pausar inte hela planen. För att stoppa framtida generering av en aktivitetsserie används **Pausa automatiken** i serievyn.

## Behörighet och aktivitetsintegration

Bakgrundskörningen använder den uttryckligen behöriga användare som senast aktiverat eller ändrat planen. Aktuell boknings- och aktivitetsbehörighet kontrolleras på nytt. Borttagen behörighet pausar planen med synlig status. Ett samtidigt författarbyte gör körningen inaktuell; en gammal författares behörighet används inte för en ny konfiguration.

Nya aktiviteter skapas genom den befintliga aktivitetsfunktionen och behåller standardhistorik, revisionsnummer och outbox. De kopplas sedan till samma återkommande serie med nya beständiga ordningsnummer. Aktivitetens typ, innehåll, samlingstid, plats och relevanta inställningar tas från den sparade grunden. Lagdelningar och målgrupper läses från aktuell mallaktivitet vid generering, så återkallad delning inte återinförs från en gammal kopia. Trupper, kallelser, närvarosvar och annan tillfällesspecifik historik kopieras inte.

Plan- och tillfällestabellerna är privata med RLS och utan direkt klientåtkomst. Den schemalagda funktionen är inte körbar av anonyma eller inloggade klienter. Klienternas funktioner gör egna behörighetskontroller. Sparande och kontrollåtgärder använder den befintliga kommandologgen med skydd mot dubbla ändringar vid återförsök.

## Installation och verifiering

- Auditdatabas: `hgcshgunvooyudvrcpig`.
- Migration: `20270120090000_booking_series_plans.sql`.
- Slutlig normaliserad MD5: `aff04354ad6b9528539076e756d40785`.
- WebTools: **build-2026-10-31-005**, **SUCCEEDED/READY**. Senast publicerade källa från build 004 användes, med endast fem bokningsfiler tillagda eller ändrade. Parallellt arbete bevarades.
- Schemalagd körning: `booking-series-plans`, varje minut, privat `internal.run_booking_series_plans()`. Riktiga schemalagda körningar har status **succeeded**.
- API: `get_booking_series_plan`, `list_booking_series_plans`, `preview_booking_series_plan`; kommandon `save_booking_series_plan` och `control_booking_series_plan`.
- Ordinarie Flutter-publicering och Flutter-förhandsversion har inte ändrats. Ingen commit eller pull request har skapats.

| Kontroll | Resultat |
| --- | --- |
| Hela befintliga lokala bokningssviten och nya seriegrundstester | Godkänd |
| Rullande horisont, daglig/veckovis/månadsvis modell och månadsdatum | Godkänd |
| Blockerat tillfälle är atomiskt; andra lediga tillfällen kan skapas | Godkänd |
| Manuell avbokning och aktivitetens undantag bevaras vid nya körningar | Godkänd |
| Idempotenta kommandon och dubbla generatorer ger inga dubbletter | Godkänd |
| Paus, återupptagning, uttryckligt återförsök och borttagen behörighet | Godkänd |
| Inaktuell författare eller konfiguration avvisas | Godkänd |
| Gemensam ändring uppdaterar väntande tider och framtida resurser | Godkänd |
| Konflikt i ett ännu inte skapat tillfälle stoppar gemensam serieändring | Godkänd |
| PostgreSQL 17.6: resursanspråk, två generatorer, redigering och serieavbokning i båda ordningar | Godkänd |
| PostgreSQL 17.6: aktivitetsgenerering mot gemensam ändring, marginaler och avbokning | Godkänd |
| Riktiga audit-API:er, aktivitetsinnehåll, revisionshistorik, audit och outbox före/efter installation | Godkänd, helt återställda transaktioner |
| Typkontroll och produktionsbygge | Godkänd |
| Publicerade vyer och gemensam framtidsförhandsvisning | Godkänd |
| Anonym förhandsvisning och direkt klientåtkomst till privat bakgrundskörning | Nekas |
| Säkerhetsrådgivare | Inga nya varningskategorier |

De två nya privata tabellerna ger avsiktlig RLS-information utan klientpolicy. Tidigare varningar om [extension i public-schemat](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public) och [skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) är oförändrade. Schemaläggningen följer [Supabases Cron-dokumentation](https://supabase.com/docs/guides/cron/quickstart).

## Gränser

En konfiguration kan innehålla högst 200 nya tillfällen och sträcka sig högst 366 dagar från sitt första datum. Slutdatum kan ligga högst 732 dagar framåt vid konfigurering. Resurserna ska tillhöra samma organisation. Aktivitetsserier med aktiva resurser från flera organisationer och tvetydiga dubbla bokningar av samma resurs stoppas. Befintlig tidszon behålls. Dessa gränser visas genom serverns validering; mer avancerade regler än daglig, veckovis och månadsvis upprepning ingår inte.

## Manuell kontroll och städning

Kontrollen gjordes i den publicerade WebTools-vyn med en privat, tillfällig organisation och fem testresurser. En veckoserie fick 17 framtida tillfällen: nio skapades direkt, ett blockerades av en avsiktlig resurskonflikt och sju väntade utanför 90-dagarsgränsen. Det blockerade tillfället skapades med samtliga tre resurser efter uttryckligt återförsök. En separat avbokad minibuss återbokades inte. Paus och återupptagning verifierades i samma vy.

En gemensam serieändring flyttade de tolv materialiserade tillfällena från 18–19 till 19–20, lade till kamera och tog bort minibussen där grundresursen fortfarande fanns. Ett manuellt undantag med alternativ plan och minibuss behölls. Alla sju väntande tillfällen fick den nya tiden och framtida resursuppsättningen utan ändrade identiteter. Serverkontrollen bekräftade 34 aktiva och 12 historiskt avbokade resursbokningar.

![Gemensam förhandsvisning av framtida tillfällen](booking_series_plans_combined_2026-10-31.jpg)

![Verifierad serieöversikt före städning](booking_series_plans_verified_2026-10-31.jpg)

Testplanen pausades och därefter togs endast den identifierade testorganisationen, dess resurser, bokningar, serie, framtida tillfällen, åtta testkommandon och tillhörande auditposter bort med exakta skyddsvillkor. Slutläget stämmer med utgångsläget: **11 resurser, 8 bokningar och 256 aktiviteter**, inga testserier, framtidsplaner, väntande testtillfällen eller kvarvarande testauditposter. Funktionen och bakgrundsjobbet är installerade; ingen befintlig serie har fått automatisk generering aktiverad. Webbläsaren är återställd till Demoklubben.

Samtliga tio ändrade implementations- och testfiler har jämförts med originalprojektet. Övrigt pågående arbete har bevarats. Ingen commit eller pull request har skapats.
