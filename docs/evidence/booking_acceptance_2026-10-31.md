# Acceptanstest: Booking Manager i TeamZone-appen och WebTools

**Resultat: godkänt i befintlig audit/testmiljö den 31 oktober 2026.** En verklig ändring sparades från den publicerade Flutter-appen och verifierades i både databasen och WebTools. Inga kodändringar behövdes under acceptanstestet.

## Avgränsning

Testet använde befintlig åtkomst till Demoklubben IF/P2012. Inga användare, kontoanknytningar, roller, capability-grants eller andra behörigheter skapades eller ändrades. Den tidigare avvisade testklubbsfixturen användes inte.

Fem separata resurser märktes `Acceptanstest 31 okt`. Aktiviteterna märktes `Acceptanstest bokningsserie 31 oktober` och förblev utkast. Inga kallelser skickades. Ordinarie aktiviteter och resurser ändrades inte.

## Genomförda kontroller

| Scenario | Verifierat resultat |
| --- | --- |
| Aktiverad seriegrund med 90-dagarsgräns | 8 nya tillfällen skapades, 1 blockerades helt och 7 väntade utanför horisonten |
| Paus från den publicerade appen | Automatiken pausades; befintliga bokningar låg kvar |
| Återförsök efter löst testkonflikt | Det blockerade tillfället skapades atomiskt med alla tre resurser; resultatet blev 9 skapade, 7 väntande, 0 blockerade |
| Återupptagning från appen | Automatiken återaktiverades utan dubbletter |
| Konflikt i ett ännu inte skapat tillfälle den 7 mars | Appen visade konflikten och erbjöd ingen bekräftelse; alla 12 befintliga aktiviteter låg kvar på sina ursprungliga tider |
| Ny förhandsvisning efter löst framtida testkonflikt | Hela ändringen kunde bekräftas |
| Verklig sparning från appen | 12 aktiviteter flyttades från 19–20 till 20–21; samma bekräftelse ändrade resurserna |
| Resursval | Kamera lades till på 11 tillfällen där grundresursen fortfarande var bokad; minibuss togs bort där den ingick i motsvarande bokningsgrupp |
| Individuella marginaler | Plan och ny kamera behöll/fick 30 minuter före och 15 minuter efter aktiviteten; omklädningsrummet följde aktivitetens egen tid |
| Manuellt resursundantag den 15 november | Alternativ plan och minibuss behölls; deras tider följde aktivitetsändringen |
| Tidigare avbokad minibuss den 22 november | Förblev avbokad och återbokades inte |
| Ännu inte skapade tillfällen | Alla 7 fick 20–21 och de nya framtida resurserna, med samma beständiga identiteter som före ändringen |
| WebTools efter appens sparning | Visade plan/kamera 19:30–21:15 och seriegrund 20–21 med rätt resurser och antal tillfällen |
| Paus i WebTools, återläsning i appen | Appen visade samma pausade status efter uppdatering |
| Aviseringar | 0 kallelser och 0 bokningsaviseringar för testuppgifterna |

Slutläget före städning var 12 testaktiviteter, 33 aktiva resursbokningar och 13 avbokade historikposter. Kommandologgen visade exakt en gemensam sparning från appen och fyra styrkommandon: paus, återförsök, återupptagning och avslutande paus från WebTools.

## Bilder från den verkliga auditmiljön

![Återförsök skapade det blockerade tillfället](booking_acceptance_retry_2026-10-31.jpg)

![Framtida konflikt stoppar bekräftelse och lämnar tiderna orörda](booking_acceptance_conflict_2026-10-31.jpg)

![Sparat resultat i den publicerade appen](booking_acceptance_saved_2026-10-31.jpg)

![WebTools visar samma seriegrund](booking_acceptance_webtools_2026-10-31.jpg)

## Städning och utgångsläge

Testplanen pausades före städning. En transaktion kontrollerade exakta testidentiteter, antal, sluttider, marginaler, manuella undantag, väntande tillfällens identiteter och kommandologg innan endast de tillfälliga uppgifterna togs bort.

Städningen omfattade fem testresurser, tolv testaktiviteter, deras återkomstregel, 46 boknings-/historikposter, seriegrund och 16 tillfällesposter, sju bokningskommandon, tretton relevanta idempotensposter samt testernas eventhistorik, audit och outbox. Befintlig organisation, lag, användare och behörigheter behölls.

Slutkontrollen stämmer med utgångsläget: **11 resurser, 8 bokningar, 256 aktiviteter, 0 framtidsplaner och 0 framtida tillfällen**. Inga acceptanstestaktiviteter eller acceptanstestresurser finns kvar.

Det tidigare återstående steget – en verklig manuell sparning från den publicerade appen mot auditdatabasen – är därmed genomfört. Testet täcker den avgränsade bokningsintegrationen; det ersätter inte en generell acceptans av alla andra TeamZone-moduler. Ordinarie produktionspublicering har inte gjorts.
