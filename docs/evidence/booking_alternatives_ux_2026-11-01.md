# Lediga resursalternativ – UX-etapp 4

## Infört

- Vid en enstaka bokning med en vald resurs kan användaren välja ”Visa lediga alternativ”. Det fungerar både när resursen är upptagen och när användaren vill jämföra andra resurser.
- Alternativen hämtas från det befintliga behörighetsstyrda API:et för exakt valt tidsintervall, inklusive resursrelationer och bokningsbara tider.
- Endast aktiva resurser som servern uttryckligen markerat som lediga inom dispositionen visas. Saknade eller motsägelsefulla svar behandlas inte som ledigt.
- Samma resurstyp visas först; alla resurstyper kan visas. Plats, eventuell kapacitet och behov av godkännande visas före valet.
- ”Välj istället” byter bara resursen i det osparade formuläret. Lag, aktivitet, rubrik, anteckning och tider behålls. Dialogrubriken visar den nya resursen.
- Resultatet försvinner om resursen eller tiden ändras, och sena svar från tidigare kontroller används inte. Slutlig tillgänglighetskontroll sker fortfarande när bokningen bekräftas.
- Tomma datum- och tidsfält hanteras utan att en tillgänglighetskontroll försöker tolka ett tomt värde.

Detta gäller enstaka bokningar med en resurs. Förslag för hela återkommande serier eller samtidiga resursgrupper ingår inte i denna etapp.

## Kontroll och omfattning

Fem kod- och testfiler ändrades. Inga nya API:er, migrationer eller paketversioner infördes. Befintliga bokningskommandon och konfliktkontroller används.

Publiceringspaketet baserades på `build-2026-11-01-005`. Övrig publicerad kod bevarades och projektfilerna synkroniserades med kontroller mot ursprungliga filhashar.

- 161 tester i publiceringspaketet godkända, inklusive tre nya tester för filtrering, ofullständiga och motstridiga svar samt sortering av resurstyp.
- Optimerat releasebygge och typkontroll godkända.

## Publicering och manuell kontroll

Publicerad som `build-2026-11-01-006`, rollout `SUCCEEDED`, build `READY`. Den samtidiga efterföljande versionen `build-2026-11-01-007` bevarade samtliga fem filer oförändrade; detta kontrollerades mot dess källpaket. HTTP 200 och rätt auditmiljö bekräftades.

Manuellt kontrollerat med befintlig inloggning:

- D-plan valdes för P2012:s träning den 5 november 17:30–19:00. Den befintliga bokningen gjorde resursen upptagen och blockerade bekräftelse.
- Serverkontrollen visade tre lediga planer för samma tid: A-plan, C-plan och Konstgräset, Helplan.
- C-plan valdes istället. Rubriken och resursvalet uppdaterades. Sammanfattningen behöll P2012, träningen och tiden 17:30–19:00.
- ”Visa alla resurstyper” visade också tillgängliga fordon, utrustning och omklädningsrum. Upptagna D-plan och Omklädningsrum 3 visades inte som alternativ.
- Byte till ett annat aktivitetsdatum tog bort tidigare resultat och krävde en ny kontroll.
- Mobilvyn vid 390 px hade ingen sidledsrullning på sidan eller i dialogen.
- Formuläret avbröts utan bekräftelse. Inga bokningar, resurser eller aktiviteter ändrades.
