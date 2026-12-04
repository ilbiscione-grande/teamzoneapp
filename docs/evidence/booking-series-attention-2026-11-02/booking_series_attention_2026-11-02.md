# Administratörens översikt över serier som behöver ses över

Datum: 2 november 2026.

Startsidan för administratörer har en ny ruta: **Framtida tillfällen att se över**. Den hämtar samma behörighetskontrollerade seriestatus som den befintliga vyn Återkommande bokningar.

- Blockerade framtida tillfällen, senaste fel och andra avvikande seriestatusar lyfts fram.
- Pausade serier utan problem räknas inte som fel. Pausade serier med blockerade tillfällen eller fel visas med information om att automatiken är pausad.
- Rutan visar totalt antal berörda serier och upp till tre serier, med rubrik, resurser och blockerade tillfällen.
- **Granska serien** öppnar direkt seriehanteringen för rätt bokning. **Visa återkommande bokningar** öppnar hela serieöversikten.
- **Uppdatera seriestatus** hämtar status på nytt. Ett misslyckat eller ofullständigt svar visas som fel, inte som besked om att inget behöver ses över.
- Funktionen visas för administratörer. Befintliga bokningar och automatiken ändras inte genom att översikten visas.

Ändringen omfattar fyra avgränsade komponentfiler. Inga databasändringar, nya API-funktioner eller paketberoenden ingår.

Verifierat: produktionsbygge och typkontroll, 199 befintliga tester samt komponentkontroller med exempeldata för urval, tre-seriersgräns, korrekt bokningsmål, pausad respektive frisk serie, laddning, fel och tomt resultat.

Publicering: `build-2026-11-02-007`, SUCCEEDED/READY i audit/test.

Manuellt verifierat i den inloggade administratörsvyn:

- Startsidan visar den nya rutan med korrekt tomläge. Den befintliga serieöversikten visar samma nuläge: inga sparade planer för framtida tillfällen.
- Uppdatera seriestatus hämtar status igen och återgår till korrekt resultat.
- Visa återkommande bokningar öppnar den befintliga serieöversikten.
- Vid 390 px mobilbredd är rutans scrollbredd samma som dess innehållsbredd (342 px), utan horisontell överströmning.
- Bilder av dator- och mobilvy har granskats. Kontrollfliken stängdes och skärmstorleken återställdes.

Eftersom verksamhetsmiljön saknar sparade serieplaner provades varningsrader och valet av rätt bokningsmål med exempeldata i komponentkontrollen. Inga verksamhetsbokningar, resurser eller serieplaner skapades eller ändrades för verifieringen.
