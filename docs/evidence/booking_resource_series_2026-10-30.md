# Resursbyte för flera serietillfällen – verifiering

WebTools har nu tre omfattningar under **Byt resurs**: ett tillfälle, **detta och följande** samt **hela den kommande serien**. De två serievalen fungerar både för fristående bokningsserier och för resursbokningar kopplade till återkommande aktiviteter.

## Regler

- Seriebytet ersätter den valda ursprungsresursen där den fortfarande är bokad. Tidigare manuella resursval lämnas kvar och visas separat i förhandsvisningen.
- ”Detta och följande” använder seriens beständiga ordningsnummer, även om ett tillfälle tidigare fått ett avvikande datum. ”Hela den kommande serien” tar även med kommande tillfällen före det öppnade tillfället.
- Pågående, passerade och avbokade bokningar lämnas kvar. Avbokade, arkiverade och pågående aktiviteter tas inte med.
- Aktiviteter utan en kommande aktiv bokning av ursprungsresursen får ingen ny bokning. Andra resurser i bokningsgruppen behålls.
- Tider, boknings-id, serietillhörighet, gruppkoppling, aktivitetskoppling och individuella tidsmarginaler behålls. Aktiviteters tider och historik ändras inte.
- Den nya resursens godkännandekrav gäller varje berörd bokning. Godkännande och bokaraviseringar återanvänder befintlig hantering.
- Alla berörda tillfällen förhandsvisas. Konflikt, ändrade versioner eller saknad behörighet stoppar hela ändringen. Gamla resurser släpps först när hela transaktionen kan sparas.

## Implementation och publicering

Den tidigare förhandsvisningen för en bokning återanvänds för varje berört tillfälle efter att hela omfattningen har låsts. Den nya förhandsvisningen är `api.preview_booking_resource_series(uuid,uuid,text)`. Sparandet använder befintligt `change_booking_resource`, med omfattning och exakt bekräftad plan. Återförsök med samma kommando ger ingen dubbel ändring.

Låsordningen följer den befintliga aktivitets-/bokningshanteringen: serie, aktiviteter, organisation och bokningar. Varje deltagande resursbokning behörighetskontrolleras. För aktivitetsserier kontrolleras läsbehörighet även för tillfällen utan ursprungsresurs. Rätt att ändra själva aktiviteten krävs inte för ett rent resursbyte; bokningsbehörighet krävs fortfarande.

- Auditprojekt: `hgcshgunvooyudvrcpig`.
- Migration: `20270108090000_booking_resource_series.sql`, installerad atomiskt med migrationsregistrering.
- Verifierad normaliserad MD5: `003a6d010370082d404fc1beae96031c`.
- WebTools: **build-2026-10-30-023**, rollout **SUCCEEDED**, build **READY**.
- Senast publicerade källa, build 022, användes. Endast resursredigeraren och bokningstyper/feltexter lades ovanpå. Parallellt arbete bevarades.
- Ordinarie Flutter-publicering och befintlig Flutter-förhandsversion är oförändrade. Ingen commit eller pull request har skapats.

## Verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintliga bokningstester och nya serieresursbytestester | Godkänd |
| Båda serieomfattningarna, från mitten och sista tillfället | Godkänd |
| Beständig serieordning efter avvikande datum | Godkänd |
| Bevarade manuella resursundantag och uteslutna pågående/tidigare/avbokade/arkiverade tillfällen | Godkänd |
| Tidigare konflikt stoppar hela bytet utan delvis ändrade bokningar | Godkänd |
| Ändrad tidigare bokning, resursförälder eller aktivitet kräver ny plan | Godkänd |
| Behörighet för alla deltagande bokningar och berörda aktiviteter | Godkänd |
| Godkännandekrav, aviseringshantering och återförsök | Godkänd |
| Samtidiga bokningar, avbokningar, två skrivare och aktivitetsändringar i PostgreSQL 17.6 | Godkänd |
| Riktiga boknings-/aktivitets-API:er samt aviserings-outbox i audit, återställd transaktion före och efter installation | Godkänd |
| Aktiviteters historik och tider samt bokningarnas individuella marginaler | Oförändrade |
| Typkontroll och produktionsbygge | Godkänd |
| Publicerade funktioner och båda typerna av serieval i webbpaketet | Godkänd |
| Anonym förhandsvisning och direkt klientanrop till intern sparfunktion | Nekas, HTTP 401 respektive saknad EXECUTE |
| Säkerhetsrådgivare | Inga nya varningskategorier |

Audit-API-testerna skapade tillfälliga aviserings-/outboxposter endast i en transaktion som återställdes. Inga testutskick gjordes. Den lokala PostgreSQL-testcontainern är borttagen.

De tidigare varningarna för [extension i public-schemat](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public) och [skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) finns kvar och har inte ändrats i detta steg.

## Manuell kontroll i publicerad WebTools

En privat tillfällig serie med fyra söndagar, 8–29 november, användes. Andra tillfället hade redan bytt till en annan manuellt vald plan.

Från 22 november visade **detta och följande** bara 22 och 29 november. Förhandsvisningen avbröts utan att sparas.

![Detta och följande omfattar rätt två tillfällen](booking_resource_series_forward_2026-10-30.jpg)

Från sista tillfället visade **hela den kommande serien** tre byten: 8, 22 och 29 november. Det manuella valet 15 november visades under ”Lämnas oförändrade”. En helplansbokning 8 november blockerade hela bytet till fjärdedelsplan.

![Tidigare konflikt stoppar hela bytet och undantaget bevaras](booking_resource_series_conflict_2026-10-30.jpg)

Efter avbokning av endast testkonflikten förhandsvisades och sparades de tre bytena tillsammans. Databaskontrollen bekräftade att alla tider var kvar på 18–19 och att andra tillfällets manuella resursval och version var oförändrade av seriebytet.

![Tre resursbyten och ett bevarat manuellt undantag](booking_resource_series_preview_2026-10-30.jpg)

## Städning och gränser

Den tillfälliga organisationen med fyra resurser, en serie och fem bokningar är borttagen efter kontroller av exakta test-id:n och förväntat slutresultat. Två testkommandoposter och organisationens testhistorik är också borttagna. Inga aviseringsposter skapades av webbläsartestet eftersom aktören själv ägde bokningarna i en privat organisation.

Slutkontrollen gav **11 resurser, 8 bokningar, 256 aktiviteter, 0 fristående bokningsserier och 0 tillfälliga testorganisationer**, samma verksamhetsantal som före testet. Befintliga verksamhetsbokningar och aktiviteter ändrades inte.

Seriebytet gäller redan skapade bokningar och ändrar inte seriens grundresurs eller återkomstregel. Det lägger inte till eller tar bort resurser. Om en aktivitet har flera separata framtida bokningar av samma ursprungsresurs stoppas seriebytet som tvetydigt; dessa bokningar kan bytas var för sig. Aktivitetsserier verifierades genom API- och samtidighetstester; webbläsarkontrollen avsåg fristående bokningsserier.
