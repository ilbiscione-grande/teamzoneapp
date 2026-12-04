# Kompaktare administratörsvy för förfrågningar

Att godkänna visar antalen förfrågningar, resursbokningar och serier i en kort sammanfattning. Introduktionen är kortare, med kvarvarande information om att grupper och serier hanteras tillsammans. Sökning ligger alltid framme; typvalet öppnas med Filter på mobil. Aktiv typ och filterantal visas även när filterpanelen är stängd. På dator är typvalet direkt tillgängligt.

Filterknappen använder aria-expanded och aria-controls. Layoutregler för den mobila filterpanelen delas med Mina bokningar. Granskningsrader, beslutssteg, behörigheter och grupperingsregler har inte ändrats.

Två ändrade filer: organization.tsx och workspace.css. Databas, API, beroenden och bokningsregler oförändrade. 216 befintliga tester godkända. Produktionsbygge och manuell kontroll redovisas nedan.

Före ändring vid mobiltest 390 × 844: antalsrutorna är 171 px höga, filterområdet 151 px och tomkömeddelandet börjar vid 731 px. Den befintliga kön är tom; inga förfrågningar skapas eller beslutas under den manuella kontrollen.

Produktionsbygge inklusive typkontroll godkänt. Publicerat som build-2026-11-02-021 i befintlig audit/testmiljö, SUCCEEDED / READY.

Efter ändring vid samma mobilstorlek: sammanfattningen är 43 px hög, filterområdet 70 px och tomkömeddelandet börjar vid 569 px, cirka 162 px högre upp. Filterknappen är 44 px hög. Manuellt verifierat öppning med Enter, val av Flera resurser, korrekt filterantal och synlig typ i resultattexten, sökning med stängd panel, bevarat typval vid återöppning och återställning av båda urvalen. Vid 320 px mobilbredd var dokument- och innehållsbredd båda 305 px, utan horisontell överströmning. Mina bokningar kontrollerades samtidigt som regression av de delade filterreglerna. På dator visas typvalet direkt och filterknappen är dold. Dator- och mobilbilder granskade. Den manuella kontrollen avsåg kontroller och tom kö; inga faktiska beslut utfördes.
