# Gemensam veckovy för planbokningar

Publicerad 1 november 2026 som `build-2026-11-01-021`. Publicering SUCCEEDED, bygge READY.

Kalender → Vecka → Resurs: **Alla planer och plandelar** visar planbokningar tillsammans i samma veckokalender. Detta är veckovyns förval. Enskilda resurser kan fortfarande väljas i samma meny.

Vyn inkluderar resurser av typen Plan och deras plandelar som också har typen Plan. Andra resurstyper, exempelvis omklädningsrum, visas inte i detta urval. Bokningarna hämtas genom det befintliga behörighetskontrollerade API:et.

Varje bokning visar resursens namn och överordnade resurs vid behov. Samtidiga bokningar placeras i skilda spalter. Dagens bredd anpassas efter antalet samtidiga bokningar, med minst 120 pixel per spalt före marginaler. Kalendern kan därför behöva rullas i sidled. Kalenderns valda timintervall gäller fortfarande. Övriga filter tonar ned bokningar som inte matchar, enligt kalenderns befintliga beteende.

Klick på en bokning öppnar dess vanliga detaljvy. Klick på en tom tid i den gemensamma vyn öppnar ett bokningsformulär där resursen behöver väljas, eftersom tom yta inte garanterar att alla planer är lediga.

Verifiering:

- Produktionsbygge och typkontroll godkända.
- Samtliga 189 automatiska tester godkända, inklusive tester av samtidiga bokningar, angränsande intervall, stabil sortering och tomma urval.
- Den verkliga kalenderkomponenten renderades med separat testdata: A-plan, B-plan och halvplan inkluderades; omklädningsrummet uteslöts. Tre bokningar renderades korrekt.
- Webbläsarkontroll av testdata visade skilda spalter med cirka 114 pixels synlig bredd, utan överlappning. Bokningen på halvplanen återanvände den andra spalten efter föregående boknings slut.
- Inga verkliga bokningar, resurser eller databasstrukturer ändrades under arbetet.
- Den publicerade veckovyn kontrollerades i den inloggade appen: Alla planer och plandelar var förvalt, nästa vecka laddades och den befintliga D-plansbokningen 5 november 17:30–19:00 visades. Den samtidiga omklädningsrumsbokningen visades inte i planurvalet.

![Publicerad veckokalender](booking_all_pitches_week_2026-11-01.jpg)

![Veckokalender med separat testdata](booking_all_pitches_fixture_2026-11-01.jpg)
