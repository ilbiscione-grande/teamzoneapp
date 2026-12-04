# Kalender och resursrelationer – UX-etapp 2

## Infört

- Kalenderns dagvy har ett direktval för en resursgrupp: en huvudresurs tillsammans med dess delar. Namnsökningen söker också i överordnade resursers namn.
- Resurser visas i ordning med föräldrar före barn, även när delarna har olika typer. Inaktiva föräldrar bevaras i gruppindelningen men visas inte som bokningsbara kalenderkolumner.
- Kalendern visar antal resurser i urvalet. Veckovyns resursval visar hela sökvägen. Delresursernas kalenderhuvud anger vilken förälder de tillhör.
- Administrationen visar resursfamiljer som träd i stället för att skilja barn från föräldrar genom typgruppering.
- ”Lägg till del” öppnar ett nytt formulär med rätt förälder samt förifylld typ, plats, tidszon, ägande, dispositionsperiod och godkännanderegel. Användaren anger namnet och sparar en del i taget. Samma flöde fungerar på en halvplan för att skapa fjärdedelsplaner.
- Ägande, dispositionsperiod och bokningsbara tider ligger i öppningsbara avsnitt. Externa resurser och befintliga dispositionsperioder öppnas direkt. Resurslistan döljs under redigering så att fokus ligger på formuläret.

## Säkerhet och omfattning

Fem kod- och testfiler ändrades. Inga nya API:er eller migrationer behövdes. Befintliga kontrollregler för resursrelationer, samtidighet, disposition och konflikter används. Inga verkliga resurser delades automatiskt och inga verksamhetsdata ändrades i arbetet.

Utgångspunkten var publicerade `build-2026-11-01-002`. Projektfilerna synkroniserades med kontroll mot sparade filhashar; publiceringspaketet bevarade övriga publicerade filer och beroendeversioner.

## Verifiering

- 152 tester i publiceringspaketet godkända.
- Tre nya tester täcker helplan/halvplan/fjärdedelsplan, syskondelar, inaktiva föräldrar, olika resurskategorier och felaktiga äldre relationer.
- Lokalt optimerat releasebygge och typkontroll godkända.

## Publicering och manuell kontroll

Publicerad som `build-2026-11-01-003`: rollout `SUCCEEDED`, build `READY`. HTTP 200 och rätt auditmiljö bekräftades.

Manuellt kontrollerat med befintlig inloggning:

- Val av Konstgräset, Helplan begränsade kalendern till en resurs.
- Återgång till alla resurser och sökning efter ”plan” visade fyra av elva resurser.
- ”Lägg till del av Konstgräset, Helplan” öppnade ett nytt formulär med rätt förälder, typ och plats. Formuläret avbröts utan att sparas.
- Öppningsbara avsnitt och dold resurslista under redigering kontrollerades.
- Mobilkalender och formulär vid 390 px hade ingen sidledsrullning på sidan.

Föreningens befintliga resurser saknade underdelar. Flernivåträdet verifierades därför med automatiska testdata, medan det riktiga gränssnittets förifyllning kontrollerades utan att skapa resurser i databasen.
