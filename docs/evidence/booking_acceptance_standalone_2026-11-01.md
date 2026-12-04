# Acceptanstest av Booking Manager – 1 november 2026

**Resultat: bokningsflödet godkänt med en noterad visningsbrist.**

Testat i befintliga audit/testmiljön, med befintlig administratör och oförändrade rättigheter. Fem tydligt märkta testresurser skapades tillsammans med en aktivitet i utkast för Demoklubben IF/P2012. Inga kallelser eller notifieringar skapades. Testdata och testhistorik är borttagna efter uttryckligt godkännande.

| Kontroll | Utfall |
| --- | --- |
| Fristående bokning | Två resurser bokades via WebTools: kvartsplan A och kamera, utan lag eller aktivitet. Tiden 17:30–19:15 sparades. |
| Senare aktivitetskoppling | Båda resurserna kopplades via förhandsvisning och bekräftelse till aktiviteten 18:00–19:00. Sparandet gjordes i mobilvy, 390 × 844. Tider och godkännandestatus behölls. |
| Resursrelationer | Bokad kvartsplan A spärrade halvplanen och helplanen. Kvartsplan B var fortfarande ledig. Resultatet visades i WebTools. |
| Nytillkommen konflikt | Efter appens förhandsvisning lades en tillfällig helplansbokning på den föreslagna nya tiden. Bekräftelsen nekades och aktiviteten samt båda bokningarna förblev oförändrade. |
| Flytt med marginaler | Efter att konflikten avbokats flyttades aktiviteten till 20:00–21:00 i appen. Båda bokningarna följde till 19:30–21:15. Samma tider återlästes i WebTools. |
| Extern disposition | Bokning av en underordnad kvartsplan nekades på stängd veckodag, stängt undantagsdatum och utanför helplanens externa dispositionsperiod. Dessa API-kontroller kördes i återställda transaktioner. |
| Behörigheter | Befintlig administratör kunde genomföra flödet. En befintlig autentiserad användare utan organisationstillgång nekades vid API-kontroll. Inga roller eller åtkomsträttigheter lades till. |
| Inställd aktivitet | Aktiviteten ställdes in via appens meny och bekräftelsedialog. Båda bokningarna blev avbokade. WebTools visade därefter resurserna som lediga. |
| Städning | Fem testresurser, tre testbokningar, en inställd testaktivitet och deras testhistorik togs bort med exakta ID och kontroll mot prefix, organisation och testaktör. |

## Noterad visningsbrist

När testaktivitetens direktlänk först öppnades med **J / IF Eksjö Fotboll** som aktiv kontext visade aktivitetens underrubrik det laget, trots att aktiviteten tillhörde **P2012 / Demoklubben IF**. Resursbokningarna visade rätt organisation och det ägande laget visades korrekt längre ned. Efter byte till rätt lagkontext blev rubriken och hanteringskontrollerna korrekta.

Källkontrollen visar att aktivitetens underrubrik hämtar förening och lag från den aktiva kontexten i `lib/src/features/calendar/event_details_page.dart`. Detta bör rättas innan flödet betraktas som färdigt även för direktlänkar mellan lag/föreningar. Bokningsdata, konfliktkontroll och behörighetskontroll fungerade. Ingen kod ändrades under acceptanstestet.

## Slutkontroll

Databasen har åter **11 resurser, 8 bokningar och 256 aktiviteter**, samma antal som före testet. Exakta test-ID kontrollerades: inga testresurser, testaktiviteter, bokningshistorik, aktivitetshistorik, aktivitetsoutboxposter eller testets dedupliceringsposter återstår.

Det ursprungliga lagvalet J / IF Eksjö Fotboll har återställts i appen och tillfällig mobilstorlek återställts.

Maskinell verifiering: `booking_acceptance_standalone_2026-11-01.json`.

Bilder från det faktiska testet:

- `booking_acceptance_hierarchy_2026-11-01.jpg`: helplan/halvplan/kvartsplan efter bokning.
- `booking_acceptance_link_mobile_2026-11-01.jpg`: förhandsvisning av aktivitetskoppling på mobil.
- `booking_acceptance_conflict_2026-11-01.jpg`: stoppad ändring vid nytillkommen konflikt.
- `booking_acceptance_moved_2026-11-01.jpg`: sparad flytt i appen med marginaler.
- `booking_acceptance_webtools_moved_2026-11-01.jpg`: samma tider återlästa i WebTools.
- `booking_acceptance_cancelled_2026-11-01.jpg`: inställd aktivitet och avbokade resurser.
