# Bokningsdetaljer och ändringar – UX-etapp 3

## Infört

- Ett tydligt huvudflöde för att ändra tid och resurser. Alternativen för enbart vissa resursbokningar och tidsmarginaler finns kvar under ”Fler ändringsalternativ”.
- Hantering av återkommande bokningar har ett eget öppningsbart avsnitt.
- Under huvudändringen döljs konkurrerande åtgärder tills ändringen avbryts eller sparas.
- Seriens omfattning visas som radioval med förklaring: detta tillfälle, detta och följande eller alla kommande. Bokningsserier och aktivitetsserier behåller sina olika API-värden.
- Resursändringar är ett frivilligt öppningsbart avsnitt. Befintliga resurser följer med utan att användaren behöver öppna avsnittet.
- Förhandsvisningen visar en sammanfattning av ändringar, aktiviteter, resursbokningar samt resurser som läggs till eller tas bort. Alla detaljer finns kvar; de visas direkt för ett enstaka tillfälle och kan öppnas vid större ändringar.
- Konflikter visas tydligt med resurs och tid, orsak, vägledning samt knappar som leder tillbaka till tids- eller resursval. Inga alternativa tider påstås vara lediga utan serverkontroll.
- Avbryt återställer ändringsformulärets ursprungliga tider och val.

## Omfattning och kontroll

Fem kod- och testfiler ändrades. Inga nya API:er eller migrationer infördes. De befintliga serverplanerna, revisionskontrollerna och den atomiska bekräftelsen används fortfarande.

Publiceringspaketet baserades på `build-2026-11-01-004`, som var den senaste versionen när arbetet började. Andra publicerade ändringar och beroenden bevarades. Projektfilerna synkroniserades med kontroll mot ursprungliga filhashar.

- 158 tester i publiceringspaketet godkända, inklusive tre nya tester för de olika serieomfattningarna.
- Typkontroll och optimerat releasebygge godkända.

## Publicering och manuell kontroll

Publicerad som `build-2026-11-01-005`, rollout `SUCCEEDED`, build `READY`. HTTP-kontrollen bekräftade 200, rätt auditmiljö och nya komponenter.

Manuellt kontrollerat med befintlig inloggning:

- Detaljvyn visar huvudåtgärden och samlade specialalternativ.
- En osparad tidsändring för en befintlig aktivitet förhandsvisades av servern. Sammanfattningen visade tre ändringar: en aktivitet och två resursbokningar, med korrekta före- och eftertider.
- Ingen bekräftelse utfördes. Ändringen avbröts och ursprungstiderna 17:30–19:00 återställdes när ändringsflödet öppnades igen.
- Kalendern visade därefter fortfarande ursprungsbokningarna.
- Vid 390 px hade varken sidan eller ändringsdialogen horisontell överfyllnad.

Kontrollbokningen var inte en serie, och en verklig konflikt skapades inte. Seriealternativen kontrollerades med automatiska tester; konfliktpanelens presentation och vägledning infördes utan förändring av de befintliga serverreglerna. Inga verksamhetsdata ändrades.
