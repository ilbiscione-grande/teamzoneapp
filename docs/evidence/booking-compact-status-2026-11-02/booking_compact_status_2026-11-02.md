# Kompakt administrationsstatus på översikten

Bekräftat tomma förfrågnings- och serielägen visas som korta statusrader. Kommande bokningar får därmed mer plats högre upp på översikten. Genvägar till förfrågningar och återkommande bokningar samt uppdatering av seriestatus finns kvar. Knapparna har minst 44 px höjd och raderna kan anpassas till smal skärm.

Endast framgångsrikt kontrollerade tomlägen komprimeras. Väntande förfrågningar, blockerade eller felande serier, laddning och hämtningsfel behåller befintlig information. Den fullständiga sidan Att godkänna behåller sitt befintliga tomläge och filter.

Verifierat automatiskt: 216 tester godkända. Komponentkontroll av serier verifierar prioritering och begränsning av ärenden, fel och laddning, oförändrad hänvisning till rätt bokning, att endast bekräftat tomläge är kompakt samt att uppdatering och serienavigering fungerar. Produktionsbygge och manuell kontroll redovisas nedan.

Ändrade filer: organization.tsx, series-attention.tsx och workspace.css. Databas, API, bokningsregler och beroenden oförändrade.

Före ändring: tom förfrågningsruta 108 px och serieruta 196 px vid 1280 px skärmbredd. Kommande bokningar började vid 566 px. Vid mobiltest 390 × 844 var motsvarande rutors höjd 132 och 272 px; kommande bokningar började vid 803 px.

Produktionsbygge inklusive typkontroll godkänt. Publicerat i befintlig audit/testmiljö som build-2026-11-02-015, SUCCEEDED / READY.

Efter ändring: båda statusrutorna är cirka 66 px höga på dator; kommande bokningar börjar vid 378 px, cirka 189 px högre upp. På mobil är rutorna cirka 87 px höga och bokningar börjar vid 556 px, cirka 246 px högre upp. Ingen horisontell överströmning: dokument- och innehållsbredd 375 px. Dator- och mobilbilder granskade. Genvägen Visa förfrågningar öppnade fullständig förfrågningsvy med filter och korrekt tomläge. Visa serier öppnade återkommande bokningar. Uppdatera seriestatus återställde korrekt kompakt status efter hämtning. Inga verksamhetsdata ändrades.
