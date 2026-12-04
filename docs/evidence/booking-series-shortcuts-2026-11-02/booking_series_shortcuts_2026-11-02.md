# Snabbfilter i återkommande bokningar

Serieöversikten visar fyra statusknappar: Alla, Att se över, Aktiva och Pausade. Knapparna visar antal och valt läge med aria-pressed. Ett nytt tryck på samma status återgår till Alla. Sökning behålls när status växlas; Rensa serieurval återställer båda.

Det tidigare separata statusfältet ersätts av direktvalen. Befintlig filtrering och prioritering av serier som behöver ses över återanvänds. Sådana serier får en särskild markering när antalet är större än noll. Under hämtning och redigering är statusknapparna låsta. Serieeditor, revisioner, förhandsvisning, sparande, paus/återupptagning och bokningsregler har inte ändrats.

På mobil visas knapparna i två kolumner, rubrik och uppdatering ligger tillsammans, och uppdateringsknappen har en tillgänglig etikett samt 44 px tryckyta. Introduktionen är kortare men anger fortfarande att bokade tider hanteras i kalendern och ligger kvar när serien pausas.

216 befintliga tester och produktionsbygge inklusive typkontroll godkända. Två ändrade filer: series-plans.tsx och workspace.css. Databas, API och beroenden oförändrade.

Före ändring vid mobiltest 390 × 844: statusrutorna 111 px höga, sök/statusfält 151 px och tomlägets information börjar vid 840 px. Befintlig serieöversikt är tom; inga serier skapas eller ändras under den manuella kontrollen.

Publicerat som build-2026-11-02-022 i befintlig audit/testmiljö, SUCCEEDED / READY. Manuellt verifierat Enter på Att se över, växling mellan aktiva och pausade, andra trycket tillbaka till Alla, direktval av Alla, sökning som behålls vid statusbyte och uppdatering, låsta knappar under hämtning samt Rensa serieurval som återställer sökning och status. Den befintliga listan är tom; inga faktiska serieändringar utfördes. Redigeringslåsningen och serieeditorn har inte provats med verklig serie i denna kontroll.

Vid 390 × 844 är statusknapparnas område 101 px högt och sökfältets område 70 px. Tomlägets information börjar vid 672 px, cirka 168 px högre upp. Uppdateringsknappen är 44 × 44 px. Vid 320 px bredd ryms knapparna i två kolumner och är minst 46 px höga; dokument- och innehållsbredd är båda 305 px, utan horisontell överströmning. På dator ligger samtliga fyra statusval på samma rad och uppdateringsknappens text syns. Mobil- och datorbilder granskade.
