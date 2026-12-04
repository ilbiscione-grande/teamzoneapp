# Hela den kommande serien – verifiering 30 oktober 2026

Det går nu att välja **Hela den kommande bokningsserien** respektive **Hela den kommande aktivitetsserien med alla resurser** i WebTools tidsändring. Valet fungerar även från seriens sista tillfälle. Det tidigare valet ”denna och följande” finns kvar.

## Beteende

- Det valda tillfällets nya start/slut bestämmer samma lokala tidsförändring för alla berörda kommande tillfällen, även sådana före det valda tillfället.
- Fristående serier omfattar framtida väntande/bekräftade bokningar. Pågående, passerade och avbokade tillfällen lämnas kvar.
- Aktivitetsserier omfattar framtida, ej arkiverade aktiviteter i läge utkast/planerad. Alla aktiva kopplade resursbokningar följer med och behåller individuella marginaler mot aktiviteten. Även aktiviteter utan resursbokningar omfattas och behörighetskontrolleras.
- Förhandsvisningen visar alla berörda tider och konflikter. En konflikt, ändrad version eller saknad behörighet stoppar hela kommandot.
- Befintliga kontroller för resursdelar, disponibla tider, nytt godkännande, sommar-/vintertid, historik, aviseringar och upprepade anrop återanvänds.

Ändringen gäller redan skapade tillfällen. Den ändrar inte seriens återkomstregel eller skapar nya tillfällen.

## Installation

- Auditdatabas: `hgcshgunvooyudvrcpig`.
- Migration: `20270105090000_booking_upcoming_series.sql`.
- Installerad atomiskt med migrationsregistrering och omladdning av API-schema.
- Kontrollerad normaliserad MD5 för installerad migration: `81ad5bd8c9359d21091834126919750c`.
- WebTools-publicering: `build-2026-10-30-018`, rollout **SUCCEEDED**, build **READY**.
- Senast publicerade WebTools-källa användes; endast de två bokningsfilerna för tidsredigerare och datatyper lades ovanpå. Övrigt parallellt arbete bevarades.
- Ordinarie Flutter-publicering och den befintliga Flutter-förhandsversionen är oförändrade.

## Verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintlig lokal bokningssvit och nya serietester | Godkänd |
| Hela serien från sista tillfället; tidigare framtida tillfällen ingår | Godkänd |
| Pågående, passerade och avbokade tillfällen bevaras | Godkänd |
| Konflikt i ett tidigare kommande tillfälle; ingen delvis sparad flytt | Godkänd |
| Ändrad tidigare bokning/aktivitet kräver ny förhandsvisning | Godkänd |
| Behörighet kontrolleras även för tidigare aktivitet utan resurser | Godkänd |
| Sommartidsgap, lokala tider, tidsmarginaler, nytt godkännande och upprepade anrop | Godkänd |
| Separata samtidiga anslutningar i PostgreSQL 17.6 | Godkänd |
| Riktiga aktivitets-API:er, historik och outbox i audit, helt återställd testtransaktion | Godkänd före och efter installation |
| WebTools typkontroll och produktionsbygge | Godkänd |
| Publicerade nya och befintliga omfattningar i webbpaketet | Godkänd |
| Anonym förhandsvisning nekas; interna hjälpfunktioner saknar klientbehörighet | Godkänd, HTTP 401 respektive nekad EXECUTE |
| Säkerhetsrådgivare | Inga nya varningskategorier; befintliga pg_net- och lösenordsskyddsvarningar kvarstår |

Den manuella kontrollen gjordes i en tillfällig privat organisation med tre söndagsbokningar. Från den sista bokningen 22 november omfattade valet även 8 och 15 november. En helplansbokning 8 november blockerade flytten av fjärdedelsplanen och tog bort möjligheten att bekräfta. Efter avbokning av enbart testkonflikten visades samtliga tre flyttar och bekräftelseknappen. Ingen tidsändring sparades i gränssnittstestet; sparandet verifierades i de återställda API-testerna.

![Konflikt i tidigare kommande tillfälle blockerar hela serien](booking_upcoming_conflict_2026-10-30.jpg)

![Alla tre kommande tillfällen visas före bekräftelse](booking_upcoming_preview_2026-10-30.jpg)

## Städning och kvarvarande begränsningar

Den tillfälliga organisationen, dess resurser, serie, bokningar och testrelaterade revisionsposter är borttagna efter kontroller av exakta test-id:n. Inga testaviseringar skapades. Slutkontrollen gav **11 resurser, 8 bokningar, 256 aktiviteter, 0 fristående bokningsserier och 0 tillfälliga testorganisationer**, samma verksamhetsantal som före testet. Den lokala testdatabasen togs bort med sin tillfälliga container.

Aktivitetsseriens nya val har verifierats via API och samtidighetstester; den manuella webbläsarkontrollen avsåg fristående bokningsserie. Återkomstregler, ännu ej skapade tillfällen och byte av resurser ingår inte i detta steg.

I arbetskopian finns en parallell tactics-migration med samma versionsnummer `20270103090000` som den tidigare installerade bokningsmigrationen. Den har inte ändrats eller installerats av detta arbete. Den nya migrationen använder ett separat senare nummer. Dubbletten behöver samordnas innan en framtida generell migrationskörning.

Ändringarna är sparade i projektet. Ingen commit eller pull request har skapats.
