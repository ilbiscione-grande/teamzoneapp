# Kalenderkontroller på en rad

Datum: 2 november 2026.

Kalenderns resursval, sökfält, filter och hjälpkontroll har samlats på en enda rad. Raden använder fasta kolumner som krymper i bredd i stället för att radbrytas.

- Resursval och sökning har kvar tillgängliga etiketter, men inga synliga etiketter som kräver en extra rad.
- Den långa resursförklaringen och användningsinstruktionen visas först när frågetecknet öppnas. Hjälpen ligger ovanpå innehållet och ökar inte kontrollradens höjd.
- I veckoläge ligger även förklaringen av den gemensamma planvyn under frågetecknet.
- På mobil visas filter som en kompakt ikon med tillgängligt namn. Antal aktiva filter finns kvar.
- Utökade filter öppnas fortfarande på uttrycklig begäran under kontrollraden.

Före ändringen var kontrollområdet cirka 115 pixlar högt på en skärm med 1280 × 900 pixlar.

Produktionsbygge inklusive typkontroll och alla 199 befintliga tester är godkända. Ändringen omfattar två avgränsade filer. Inga bokningsregler, API:er eller verksamhetsdata har ändrats.

Publicerad i audit/test som `build-2026-11-02-009`, SUCCEEDED/READY.

Manuell kontroll i den inloggade vyn:

- Dator, 1280 × 900: området minskade från cirka 115 till 40 pixlar. Alla fyra kontroller har samma överkant. Kalenderns topp flyttades från cirka 318 till 239 pixlar.
- Mobil, 390 × 844: raden är 44 pixlar hög; alla fyra kontroller ligger på samma rad utan horisontell överströmning.
- Vid 320 pixlars bredd är raden fortfarande 44 pixlar hög i dag-, vecko- och listläge, med samma överkant för varje kontroll och ingen horisontell överströmning.
- Sökning efter Konstgräset gav rätt resurskolumn. Resursvalet och antal aktiva filter uppdaterades korrekt.
- Hjälptexten blev synlig vid öppning, samtidigt som kontrollradens höjd och kalenderns topp var oförändrade.
- Utökade filter kunde öppnas och stängas.
- Dator- och mobilbilder har granskats. Kontrollfliken stängdes och skärmstorleken återställdes.
