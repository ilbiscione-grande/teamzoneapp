# Snabbfilter och kompaktare överdel i Mina bokningar

Statusantalen Bokade och Väntande är nu vanliga knappar med aria-pressed. Ett tryck väljer statusen, ett till tryck på samma knapp återställer alla statusar. Valet återanvänder befintlig statusfiltrering och behåller sökning och period. Vald status markeras visuellt och i resultattexten.

Överdelen har kortare introduktionstext. På mobil ligger rubrik och uppdateringsknapp på samma rad, med en 44 px ikonknapp med tillgänglig etikett. Statusknapparna har minst 44 px höjd och kortare synliga namn så att de ryms på samma rad. Fullständig benämning på väntande bokningar finns i knappens tillgängliga etikett.

Två ändrade filer: organization.tsx och workspace.css. Databas, API, bokningsregler och beroenden oförändrade. 216 befintliga tester godkända. Produktionsbygge och manuell kontroll redovisas nedan.

Före ändring i mobiltest 390 × 844: statusrutorna 113 px höga; första bokningsdag började vid 777 px.

Produktionsbygge inklusive typkontroll godkänt. Publicerat och slutkontrollerat som build-2026-11-02-020 i befintlig audit/testmiljö, SUCCEEDED / READY. Den föregående versionen 019 verifierade interaktionen; slutversionen justerade CSS-prioritet så att uppdateringsknappen verkligen blir 44 × 44 px.

Manuell kontroll: väntande gav noll träffar och korrekt valt läge; Enter på Bokade visade den bekräftade bokningen och avmarkerade väntande. Statusfältet följde snabbknapparna, och ändring i fältet markerade rätt snabbknapp. Vald period och sökning behölls när status växlades och när bokningarna uppdaterades. Andra trycket på samma status återställde alla statusar. Rensa bokningsurval återställde sökning, period och status.

Slutlig mobilmätning vid 390 × 844: statusknapparna 46 px höga på samma rad, uppdateringsknapp 44 × 44 px och rubrikrad 44 px hög. Första bokningsdag börjar vid 598 px, cirka 179 px högre än tidigare. Vid mobilbredd 320 ligger båda statusknapparna på samma rad; dokument- och innehållsbredd är båda 305 px, utan horisontell överströmning. Datorvyn visar uppdateringsknappens text och samtliga urvalsfält direkt. Dator- och mobilbilder granskade. Inga verksamhetsdata ändrades.
