# Bokning till aktivitet – leverans 30 oktober 2026

De tre första delarna i den godkända planen är genomförda: resursstatus på aktivitet, konfliktsäker tidsändring och ett uttryckligt val av ändringens omfattning i WebTools.

## Funktioner

- Ändra tiden för en enskild resurs eller alla kvarvarande resurser i en bokningsgrupp utan att ändra aktivitetens tider. Skillnaden blir bokningsmarginaler vid nästa aktivitetsflytt.
- Flytta i stället aktiviteten och samtliga kvarvarande kopplade bokningar. Behörighet att hantera aktiviteten krävs utöver behörigheten till den valda bokningen.
- Förhandsvisningen visar varje berörd resurs, gammal och ny tid samt eventuellt nytt godkännande. Bekräftelse krävs innan något sparas.
- Servern kontrollerar aktuella bokningar, aktivitetsrevision och berörda resursers/överordnade resursers revisioner på nytt vid sparandet. En gammal förhandsvisning eller konflikt stoppar hela ändringen.
- Samma befintliga aktivitetskommando används vid flytt från båda vyerna. Ingen motsatt synktrigger har införts som kan skapa en återkopplingsslinga.
- Avbokade och nekade resurser finns kvar i aktivitetens resurslista. När en tidigare bokad resurs saknar aktiv ersättning visas ett tydligt meddelande. Aktiviteten och övriga resurser lämnas kvar.
- Resurslistan kan uppdateras manuellt och hämtas på nytt vid återgång från bakgrund samt vid ändrad aktivitetstid. Fel vid hämtning visas med möjlighet att försöka igen.
- Fristående bokningar kan tidsändras utan att skapa aktiviteter.

## Konflikter, samtidighet och behörighet

Flytt återanvänder skyddet för helplan, halvplan, kvartplan och vidare delning, samt öppettider och dispositionsperioder. Alla resurser måste kunna flyttas, annars återställs hela kommandot inklusive revisioner och aviseringar. Flytt från bokningsvyn är idempotent vid oförändrade återförsök.

Avbokning och godkännandebeslut har anpassats till samma låsordning som tidsändringar, även genom äldre API:er. Det motverkar låskonflikter mellan samtidiga tidsändringar, avbokningar och aktivitetsflyttar. En tidigare bokare vars organisationsbehörighet har tagits bort får inte ändra tiden enbart på grund av sitt gamla bokarskap.

## Verifiering

- Hela den lokala bokningssviten är godkänd, inklusive tidigare säkerhet, disposition, veckotider, resursträd och aktivitet till bokning.
- Nya funktionstester täcker marginaler, aktivitets- och gruppflytt, fristående bokningar, idempotens, gamla förhandsvisningar, resursrevisioner, helplan–delresurskonflikter, avbokningshistorik och behörigheter.
- Fleranslutningstester i isolerad PostgreSQL 17.6 är godkända: konkurrerande resursbokningar, två samtidiga förhandsvisningar, avbokning och aktivitetsflytt i båda ordningsföljderna. Även tidigare samtidighetstester passerar.
- Verkliga API-kommandon mot audits fullständiga datamodell är verifierade både före och efter installationen. Testtransaktionerna återställdes helt. Kontroll inkluderar aktivitetens revisionshistorik och händelsekö.
- 33 riktade Flutter-tester är godkända. Dart-analys av modellen, TypeScript-kontroll och produktionsbyggen för Flutter och WebTools är godkända.
- Publicerad Flutter-fil matchar det lokalt byggda resultatet, SHA256 `d0ee72c4ebb5940066e6fec3af68289226684001c6a204b9833683ab0ab3ba25`.
- Anonymt anrop till förhandsvisnings-API:t nekas med HTTP 401. Privata hjälpfunktioner är inte körbara av vanliga klientroller.
- Manuell kontroll i testappen visar befintlig avbokad resurs tillsammans med kvarvarande bokningar. WebTools förhandsvisning av en 30-minuters aktivitetsflytt visar bevarade marginaler för minibuss och rätt tid för kamera. Förhandsvisningen avbröts utan att spara.

## Installation och data

- Auditprojekt: `hgcshgunvooyudvrcpig`.
- Migration: `20261231090000_booking_reverse_sync.sql`, normaliserad MD5 `d4672663ba4c18e3eccfcff198175201`.
- WebTools första publicering: `build-2026-10-30-013`, lyckad. Slutlig formuläranpassning: `build-2026-10-30-015`, lyckad publicering (SUCCEEDED, bygget READY). Formulärets stil och slutliga förhandsvisning är även kontrollerade i webbläsaren.
- En parallell WebTools-publicering bevarades genom att dess aktuella källarkiv användes för formuläranpassningen. Inga andra funktioner ersattes med äldre källkod.
- Flutter-testkanal: `booking-safety`, version `d359d6519e01360d`, publicerad. Ordinarie Flutter-app har inte ersatts.
- Testapp: https://teamzoneapp-b02a2--booking-safety-5hsymkm1.web.app
- WebTools: https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar

Efter API-kontrollerna finns samma 11 resurser, 8 bokningar och 256 aktiviteter som före installationen. Inga riktiga aktiviteter eller bokningar har ändrats genom gränssnittskontrollerna. Säkerhetsrådgivarens befintliga anmärkningar är oförändrade. Den isolerade testdatabasen har tagits bort.

## Återstående avgränsningar

Tidsändringen gäller ett aktivitetstillfälle, en resurs eller en bokningsgrupp. Flytt av hela återkommande serier är nästa separata steg i planen. Resursändringar ändrar inte automatiskt aktivitetens fritext för plats, plan eller underlag. Avbokade resurser återbokas inte automatiskt när en aktivitet återställs, och historiska avslutade bokningar flyttas inte med en aktivitet.

## Bilder från slutkontrollen

Förhandsvisningen på bilden avbröts utan att sparas.

![Förhandsvisning av tidsändring](booking_time_preview_2026-10-30.jpg)

![Resursstatus på aktivitet](booking_resource_status_2026-10-30.jpg)
