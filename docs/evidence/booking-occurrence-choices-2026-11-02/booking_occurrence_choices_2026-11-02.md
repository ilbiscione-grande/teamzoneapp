# Hjälp att lösa krockar i bokningsserier

Datum: 2 november 2026.

Publicerad i audit/test som `build-2026-11-02-004`, status SUCCEEDED/READY.

## Funktion

- Förhandsvisningen namnger varje vald resurs eller plandel som är blockerad. Den skiljer på upptaget och bokning utanför dispositionsperiod eller bokningsbara tider. Andras bokningsdetaljer lämnas inte ut.
- **Hitta lediga alternativ** kontrollerar tider samma dag, med 30 minuters steg upp till två timmar tidigare eller senare, med oförändrad längd.
- För en ägarinställd planindelning kontrolleras även andra plandelar med samma omfattning vid ursprunglig tid. Halvplan ersätts med halvplan, fjärdedel med fjärdedel och ¾-plan med ¾-plan.
- Ett valt alternativ ändrar bara det aktuella datumet. Hela serien kontrolleras igen och ändringen visas under tillfällen med egna val. Varje undantag kan återställas.
- Sparandet jämför den nya serverkontrollen med den granskade planen. Om tillgänglighet eller resursrevisioner ändrats krävs en ny förhandsvisning. En komplett resursgrupp bokas tillsammans vid varje accepterat tillfälle.
- Alternativ är förslag, inte reservationer. Sökningen omfattar samma dag och motsvarande delar av samma plan. Andra dagar, andra anläggningar och kombinationer av både ny tid och ny plandel ingår inte i automatförslagen.

## Verifiering

- Produktionsbygge inklusive typkontroll godkänt.
- 199 automatiska tester godkända, inklusive täckningsgrad, identitet för ändrat datum, bevarad längd och ofullständiga tillgänglighetssvar.
- Autentiserade databastester: halvplansbyte för ett datum, tidsändring av tre kompletta fjärdedelar, övriga veckor oförändrade, idempotent återförsök, inaktuell plan när ett alternativ tas av någon annan, dispositionsregler och avvisade dubbla, okända, datumöverskridande eller längdändrande undantag.
- Tidigare kontroller av gruppsekvens, avbokning av hela serien och nekad åtkomst för utomstående är godkända även med den nya funktionen.
- Alla databastestdata återställdes med rollback. Kontroll visade noll kvarvarande testorganisationer.
- Behörigheter verifierade: anonym får inte anropa API:t, inloggad får använda det behörighetskontrollerade API:t och internfunktionen kan inte anropas direkt av inloggad klient.
- Säkerhetsrådgivarens befintliga resultat är oförändrade: 136 informationsposter om RLS utan policy samt befintliga varningar om pg_net i public och lösenordsskydd. Inga ändringar av tabellbehörigheter eller autentisering ingår.

## Manuell kontroll

I den inloggade WebTools-vyn, utan att spara bokningar:

1. Halvplan A, måndagar 2 november–25 januari, 18:00–19:30: 8 av 13 tillfällen bokningsbara.
2. Första tillfället visar blockerad Halvplan A. Sökningen visar bland annat 19:30–21:00.
3. Val av 19:30–21:00 ger 9 av 13 bokningsbara tillfällen och ett separat datumval för 2 november. Huvudtiden står kvar på 18:00–19:30.
4. Återställning ger åter 8 av 13 tillfällen och tar bort undantaget.
5. Samma sökning för ¾-plan behåller tre valda delar och pekar ut den blockerade fjärdedelen.
6. Sökning för januari, efter den befintliga dispositionsperiodens slut, ger inga falskt lediga alternativ.
7. Slutversion: ¾-planens datumval ökar även där antalet från 8 till 9. Valet visas med ett kort omfattningsnamn och korrekt svensk text.
8. Mobilkontroll vid 390 px: dialogen och förhandsvisningen har ingen horisontell överströmning. Utkastet avbröts, kontrollfliken stängdes och skärmstorleken återställdes.

Migration: `20270125090000_booking_series_occurrence_choices.sql`. Endast den nya migrationspostens automatiska datum justerades för att följa projektets befintliga migrationsordning.

Ändringen bygger vidare på den senaste publicerade källan med sju avgränsade projektfiler; paketberoenden och övriga funktioner har inte ändrats.
