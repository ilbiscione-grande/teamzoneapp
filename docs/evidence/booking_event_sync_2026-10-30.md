# Aktiviteter och resursbokningar – 30 oktober 2026

Första steget från aktivitet till bokning är installerat i audit/test.

## Beteende

- Flytt av aktivitet flyttar pågående och framtida kopplade bokningar. Bokningsmarginaler före och efter aktiviteten bevaras.
- Samtliga bokningar flyttas atomiskt. Konflikt med helplan, halvplan eller delad halvplan stoppar hela ändringen.
- Tillgänglighet och disposition kontrolleras genom hela resursträdet.
- Avbokning eller arkivering av aktivitet avbokar dess kvarvarande bokningar och frigör resurserna.
- Flytt kan kräva nytt godkännande. Gruppaviseringar samordnas.
- Bokning från en inaktuell aktivitetsvy avvisas av de uppdaterade klienterna.
- Återställning av aktivitet återbokar inte resurser automatiskt. Historiska avslutade bokningar skrivs inte om.
- Bokningshistorik hindrar permanent radering av aktiviteten.

## Installation

- Databas: audit, hgcshgunvooyudvrcpig.
- Migration: 20261230090000_booking_event_sync.sql, normaliserad MD5 0bbe2ffd7ced1fa4f9f763434fe0d3d1.
- WebTools: build-2026-10-30-010, lyckad publicering.
- Flutter: separat booking-safety-kanal, version 7508de2971ffbfc5. Ordinarie apppublicering har inte ersatts.
- Testapp: https://teamzoneapp-b02a2--booking-safety-5hsymkm1.web.app

## Verifiering

Lokala bokningstester, samtidighetstester i PostgreSQL 17.6, 23 Flutter-tester, riktad Dart-analys samt produktionsbyggen för Flutter och WebTools är godkända. Verkliga API-kommandon i audit verifierades med återställning av testtransaktionerna: marginaler, gruppflytt, resurskonflikter, gamla aktivitetsankare, avbokning, återställning, veckoserier, behörighet och idempotens.

Bestående data efter kontrollerna: 11 resurser, 8 bokningar och 256 aktiviteter. Inga tillfälliga testresurser eller testaktiviteter finns kvar. Säkerhetsrådgivarens tidigare anmärkningar är oförändrade.

## Inloggningsrättning

Testappens lösenordsinloggning blockerades av inloggningstjänstens lista över tillåtna webbadresser innan lösenordskontrollen. Exakt denna testadress har lagts till endast för auditprojektet. auth-password-sign-in version 18 är aktiv; övrig publicerad funktionskod bevarades.

Verifierat utan kontouppgifter: testadressen och ordinarie appadress får HTTP 200 vid förfrågan om tillåtelse; okänd adress får fortfarande 403. Tom inloggningsförfrågan från testadressen når valideringen och får 400. Användaren har därefter loggat in med sitt konto. Manuell kontroll av den inloggade aktivitetsvyn är genomförd: redigeringsdialogen visar information om bokningsflytt, bevarade marginaler, konfliktstopp och nytt godkännande. Dialogen för att ställa in aktivitet visar att resursbokningar avbokas, kallelser återkallas och återaktivering kräver ny bokning. Båda dialogerna stängdes utan att spara eller bekräfta ändringar. Aktivitetens datum och tider är oförändrade. Inga konsolfel noterades.

## Nästa steg

Den manuella kontrollen är klar. Nästa utvecklingssteg är att planera motsatt riktning, från ändrad bokning till aktivitet, separat. Den riktningen ingår inte i denna leverans.
