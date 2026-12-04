# Aktivitetens identitet vid direktlänk

Aktivitetssidan visar föreningen och det ägande laget från aktiviteten även när ett annat lag är valt i sidomenyn. Sidomenyns val ändras inte. Samma identitet visas i den hopfällda rubriken.

Sidan använder endast användarens redan tillgängliga, behöriga sammanhang. En uttryckligen vald delad läsvy behåller sina begränsningar även om användaren också har ett starkare ägarsammanhang. Hanteringskontroller kontrollerar också aktivitetens förening.

## Genomförd kontroll

- 55 automatiserade tester godkända: identitetsval, aktivitetssida och delad åtkomst.
- Kodanalys av sju berörda filer utan anmärkningar.
- Releasebygge för webb godkänt; miljökontrollen pekar på audit.
- Sju käll- och testfiler synkroniserades till projektet med kontroll mot ursprungliga filinnehåll.
- Ingen databas, bokning, aktivitet eller behörighet har ändrats.

## Manuell verifiering och publicering

Testappens befintliga direktlänk till aktiviteten ”Huskvarna IF – P2012” visade ”Demoklubben IF · P2012”, samtidigt som sidomenyn behöll ”J, IF Eksjö Fotboll”. Samma korrekta identitet visades på deltagarfliken. Åtgärdsmenyn kunde öppnas och innehöll hanteringsåtgärder; inga åtgärder genomfördes.

Den verifierade testversionen publicerades till https://app.teamzoneapp.se den 1 november 2026. Ordinarie app svarade HTTP 200 och dess programfil hade exakt samma SHA-256 som det lokala releasebygget och testappen.

- Hostingversion: `0dff077e35144a74`.
- Återställningskanal: `pre-event-identity-20261101` (30 dagar).
- Föregående version: `a0a172c044b17b1a`.
- Maskinläsbart publiceringsbevis: `event_link_publication_2026-11-01.json`.

Bygget gav en varning om Cupertino-ikonfont, men slutfördes. Det finns ingen ny databasinstallation i denna ändring.
