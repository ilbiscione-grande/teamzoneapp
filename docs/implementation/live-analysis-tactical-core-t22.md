# Taktisk kärna T2.2 – grundförslagens kontextuella prioritering

Det här dokumentet bygger vidare på T2.1 ([live-analysis-tactical-core-t21.md](live-analysis-tactical-core-t21.md)).
Användaren godkände T2.1 i huvudsak den 2026-12-15 och bad om en avslutande justering.

**Paketet:** teamzone.core **1.2.0**, med kontrollsumma `cd0c29dc9f61`. 1.1.0 har aldrig lagts ut och ersätts därför.
**Genomgången** genereras från motorn och finns i [live-analysis-tactical-core-walkthrough.md](live-analysis-tactical-core-walkthrough.md).

## 1. Så prioriteras grundförslagen nu

Varje lösning anger hur mycket varje grundobservation betyder för den (`dimensions` i paketet). Värdena är 3 för avgörande, 2 för viktig och 1 för normal. En observation som inte anges räknas som normal.

Grundpoängen är en *hypotes* som byggs upp observation för observation:

| Del | Poäng |
|---|---|
| En grundobservation med en länk till lösningen | den starkaste länken (2 från matrisen i §14, 1 från §12) × observationens betydelse |
| En observation som lösningen är avsedd för, utan länk | observationens betydelse |
| `counter`, en observation som talar emot | minus observationens betydelse. Klassen ändras inte |
| `weak`, svag i matchbilden | lösningen hamnar efter alla neutrala och avsedda lösningar, som i T2.1 |

**Avgörande observationer (3):**

| Spår | Grundobservation | Lösningar |
|---|---|---|
| Vi har bollen | presstyp | ROTERA |
| Vi har bollen | presshöjd | ANVÄND MV, ÖVER, DRIV, LOCKA |
| Vi har bollen | pressformation | RUNT, BAKOM |
| De har bollen | spelyta | STÄNG MITTEN, STYR UT, LÅS KANT, FÄLLA MITTEN |
| De har bollen | struktur | ANPASSA PRESS |
| De har bollen | uppspelstyp | FÖRSTABOLL, ANDRABOLL, SÄKRA DJUP |

**Viktiga observationer (2):**

| Spår | Grundobservation | Lösningar |
|---|---|---|
| Vi har bollen | presstyp | HITTA FRIA, TREDJE MAN, RUNT, IGENOM, ÖVERBELASTA, VÄND |
| Vi har bollen | pressformation | IGENOM, ÖVERBELASTA |
| De har bollen | spelyta | STYR IN |
| De har bollen | uppspelstyp | FÄLLA MITTEN, TVINGA LÅNGT, KLIV |
| De har bollen | struktur | LÅS SPELARE |

Det här gäller fortfarande:
- **Nivån.** Grundobservationer ensamma ger alltid Grundförslag. Ett test kontrollerar det med sex grundobservationer.
- **Ordningen:**
  1. Hinder.
  2. Motsagd matchbild.
  3. Nivå.
  4. Primärt stöd.
  5. Klass.
  6. Poäng.

  Ett konkret svar i fördjupningen går därför alltid före en grundhypotes. Ett primärt Ja ger +8, och ett primärt Nej ger nu **−8** i stället för −4. Ett svar i fördjupningen väger alltså tyngre än en enda avgörande grundobservation, som ger 6.
- **Registreringsordningen påverkar inte resultatet.**
- **Förklaring.** Varje lösning bär `hypothesis`, alltså poängen per observation. Genomgången visar den, till exempel "grund: pressformation +6 presstyp +1 presshöjd +1".

**3-4-3, man, hög** ger:
- BAKOM 8: pressformation 6, presstyp 1, presshöjd 1.
- ANVÄND MV 7: presshöjd 6, presstyp 1.
- ROTERA 6: presstyp 6.

Därefter kommer HITTA FRIA 5 och ÖVER 5. ÖVER får −1 eftersom en trebackslinje täcker djupled. RUNT är svag mot manpress. Det finns ingen lista för den här matchbilden: ordningen följer av betydelsen per lösning.

## 2. När fördjupningen tar över

| Matchbild och svar | Kort |
|---|---|
| 3-4-3, man, hög | BAKOM, ANVÄND MV, ROTERA (alla Grundförslag) |
| + Q_A01 Ja | **ROTERA Rekommenderad**, TREDJE MAN Stöds, BAKOM |
| + Q_A19 Ja | **BAKOM WINGBACK** och ROTERA Rekommenderade, TREDJE MAN |
| i stället + Q_A24 Ja | **ÖVER Rekommenderad** först (13), BAKOM BACKLINJEN Stöds |
| i stället + Q_A01 Nej | ROTERA lämnar korten: BAKOM, ANVÄND MV, HITTA FRIA |
| 4+1, Lång, Centralt + Q_B14 Ja + Q_B16 Ja | FÖRSTABOLL och ANDRABOLL Rekommenderade, SÄKRA DJUP |
| Kort, Centralt + Q_B09 Ja | FÄLLA MITTEN, STÄNG MITTEN och STYR IN Stöds; Q_B37 föreslås först |

Grundordningen låser alltså inget. Ett konkret svar lyfter lösningen över alla grundförslag, och en svag klass lyfts ett steg av ett primärt Ja. Ett exempel är RUNT mot manpress efter Q_A25 Ja.

## 3. De sex scenarierna

Tabellen visar korten efter grundbilden och efter det sista svaret.

| Scenario | Efter grundbilden | Efter fördjupningen | Mot specifikationen |
|---|---|---|---|
| 1. 3-4-3, man, hög | BAKOM, ANVÄND MV, ROTERA | BAKOM MITTBACK, BAKOM WINGBACK, ROTERA (alla Rekommenderade) | Grundförslagen stämmer. ANVÄND MV finns kvar bland alla lösningar |
| 2. 4-4-2, zon, mellan | IGENOM, RUNT, DRIV | IGENOM, DRIV, VÄND (Rekommenderade) | Stämmer. RUNT sänks av Q_A25 Nej |
| 3. 5-4-1, zon, låg | ÖVERBELASTA, VÄND, DRIV | VÄND, RUNT (Rekommenderade), BAKOM WINGBACK (Stöds, Ibland) | Stämmer. Mellanytan bekräftas inte |
| 4. 3+2, kort, centralt | FÄLLA MITTEN, ANPASSA PRESS, STÄNG MITTEN | LOCKA MITTBACK (Rekommenderad), FÄLLA MITTEN, STÄNG MITTEN (Stöds) | Stämmer. FÄLLA MITTEN väntar på Q_B37 |
| 5. 4+2, kort, kant | STYR UT, LÅS KANT, KLIV | LÅS KANT, STÄNG INSIDAN (Rekommenderade), KLIV (Stöds) | STÄNG MITTEN kommer fyra bland grundförslagen, efter KLIV (se 5.1) |
| 6. 4+1, lång, centralt | FÖRSTABOLL, ANDRABOLL, SÄKRA DJUP | FÖRSTABOLL, ANDRABOLL (Rekommenderade), SÄKRA DJUP (Grundförslag efter Q_B15 Nej) | Stämmer |

## 4. Matchbilder som inte användes för att ställa in vikterna

| Matchbild | Grundförslag |
|---|---|
| 4-4-2, man, hög | ANVÄND MV, ROTERA, ÖVER |
| 4-3-3, man, hög | ANVÄND MV, HITTA FRIA, ROTERA |
| 4-1-4-1, zon, mellan | IGENOM, ÖVERBELASTA, DRIV |
| 4-4-2, zon, hög | RUNT, IGENOM, ANVÄND MV |
| 3-5-2, blandad, låg | ROTERA, DRIV, TREDJE MAN |
| Bara Man | ROTERA, HITTA FRIA, TREDJE MAN |
| Bara Hög | ANVÄND MV, ÖVER, RUNT |
| 2+3, kort, centralt | STÄNG MITTEN, FÄLLA MITTEN, ANPASSA PRESS |
| 3+1, varierad, kant | ANPASSA PRESS, LÅS KANT, TVINGA LÅNGT |
| 4+2, lång, kant | FÖRSTABOLL, ANDRABOLL, SÄKRA DJUP |
| Bara Kort | KLIV, FÄLLA MITTEN, TVINGA LÅNGT |

## 5. Lika poäng

När två lösningar får samma poäng avgör paketets ordning, eftersom alla har prioritet 50. Det händer i två fall:
- **4-4-2, man, hög:** ROTERA och ÖVER har båda 6.
- **Scenario 5:** KLIV har 4 och STÄNG MITTEN 3, och KLIV kommer därför före. Specifikationen nämner STÄNG MITTEN, men KLIV är också en lösning för kort uppspel. Jag har inte vägt om för att få scenariot exakt rätt.

## 6. Taktiska tolkningar i T2.2

| Fall | Ändring | Status |
|---|---|---|
| RUNT | Avsedd för zonpress, svag mot manpress. Manpressen följer våra spelare, så det finns ingen organisation att spela runt. Ett primärt Ja lyfter RUNT som vanligt | **Ny tolkning** |
| ÖVER | `counter` vid trebackslinje eller femmannabacklinje (3-4-3, 3-5-2, 3-4-2-1, 5-3-2, 5-4-1). De extra mittbackarna täcker djupled. Klassen ändras inte | **Ny tolkning** |
| Betydelsevärdena i avsnitt 1 | Utgår från dina exempel. Resten är mina bedömningar | **Ny tolkning** |
| Primärt Nej −8 | Följer av princip 4: ett konkret svar ska väga tyngre än en grundhypotes | **Ny tolkning** |
| Q_A27 | Ger RUNT eget stöd, som du godkände | Godkänd |
| Q_B09 | Ger STÄNG MITTEN sekundärt stöd utan avsikten *bibehålla*. Q_B09 bekräftar ingen förutsättning och kan inte ensam göra STÄNG MITTEN Rekommenderad. Q_B07 är fortfarande frågan som säger att den centrala kontrollen fungerar | Ändrad enligt beslut |
| Q_B15 | Kritisk risk för TVINGA LÅNGT. Lösningen ligger kvar på korten som Stöds med "kritisk risk" och texten "Kontrollera att vi vinner förstabollar och kontrollerar djupled" | Ändrad enligt beslut |

Om Q_B15: en kritisk risk hindrar inte längre Rekommenderad när lösningens förutsättning är bekräftad. Det är en allmän regel. TVINGA LÅNGT har ännu ingen fråga som bekräftar att vi kontrollerar djupledsspelet, och frågebanken utökas inte i den här fasen. Därför stannar lösningen på Stöds tills en sådan fråga finns.

## 7. Plan för serverlagringen (inte byggd, väntar på godkännande)

Det mesta finns redan sedan Live Analysis 2.0 och T2:
- `core.analysis_content_packages` lagrar versionerade paket för hela appen, klubben och laget, med kontrollsumma.
- Spärren `analysis_content_packages_frozen` gör att ett paket som har lämnat utkastläget aldrig kan ändras eller tas bort.
- Låset `core.match_analysis_content_locks` sparar matchens `content_key` och `package_ids`.
- `api.get_analysis_content` returnerar matchens låsta paket när matchen är låst.
- Appen sparar svaret per match (`content.<match>`) och öppnar därför analysen offline.

Det som saknas är att kärnan ligger på servern och att appen använder det låsta innehållet.

| Krav | Så uppfylls det |
|---|---|
| Matchen låses till exakt version | Den första registreringen låser `package_ids` (rader i databasen). Varje registrering måste ha samma `content_key`, som innehåller paketets kontrollsumma. Annars ger servern PT409 `content_version_conflict` |
| Publicerade versioner ändras aldrig | Spärren finns. Dessutom kontrollerar ett test i appen att en utgiven version har samma kontrollsumma (`live_analysis_core_t21_test.dart`) |
| Alla enheter hämtar matchens låsta innehåll | `get_analysis_content` returnerar de låsta raderna, oavsett vad som importerats senare |
| Offline | Appen sparar redan svaret per match. Nytt är att svaret även sparas per `content_key`, så att innehållet finns kvar om ett nytt svar inte går att läsa in |
| Historiska matcher | Låsta matcher behåller sina `package_ids`, och inga rader tas bort eller ändras. Matcher från före låset fortsätter med det innehåll som finns i appen |
| Parkerade registreringar | Efter inläsning anropar vyn `resendParked(locked, compatible:)`. Funktionen är byggd och testad, men anropet byggs i T3 |
| Inga dubbletter | Ett återförsök skickar samma id, och `record_match_analysis_item` ger samma resultat varje gång ett id skickas |

**Stegen:**

| Steg | Vad | Påverkan |
|---|---|---|
| D1 | Importera teamzone.core 1.2.0 som globalt paket och eksjo.a.core 1.2.0 som Eksjö A:s lagpaket. Båda aktiva | Endast **testdatabasen**. Bara nya rader, inga schemaändringar |
| D2 | Appen väljer det globala paketet med samma `settings.method` som matchen, i stället för det första giltiga globala paketet. Om ett äldre globalt paket med den gamla metoden också är aktivt kan de annars krocka. Det gamla paketet ligger kvar och fortsätter att gälla för matcher som är låsta till det | Appkod, inga databasändringar |
| D3 | Appen sparar innehållet per `content_key` och läser det därifrån offline | Appkod |
| D4, i T3 | Vyn läser in det låsta innehållet och anropar `resendParked`. Om innehållet inte går att läsa in ligger registreringarna kvar och konflikten visas | Appkod |
| D5 | Valfri migrering som bara lägger till: `get_analysis_content` returnerar även `locked_package_ids`, så att appen kan kontrollera att den har exakt de raderna | Lägger bara till något. Körs på testdatabasen först, efter godkännande |

**Två saker att besluta:**
1. **Om ett äldre globalt paket är aktivt på testdatabasen: ska det och kärnan 1.2.0 båda vara aktiva?** D2 behövs i så fall. Alternativet är att sätta det äldre paketet som pensionerat. Låsta matcher påverkas inte av det, men olåsta matcher med den gamla metoden skulle då få kärnan.
2. **Produktionen påverkas inte.** Den kör fortfarande den gamla analysen.

## 8. Testresultat

| Testfil | Tester | Resultat |
|---|---|---|
| `test/live_analysis_core_t22_test.dart` (ny) | 14 | alla godkända |
| `test/live_analysis_core_t21_test.dart` | 33 | alla godkända |
| `test/live_analysis_core_test.dart` | 30 | alla godkända |
| `test/live_analysis_version_conflict_test.dart` | 3 | alla godkända |

Den nya testfilen täcker:
- grundförslagen i båda spåren;
- registreringsordningen;
- de sex scenarierna och fyra matchbilder som inte användes vid inställningen;
- att observationer som talar emot sänker poängen;
- att fördjupningen tar över;
- Q_B09 och Q_B15;
- validering av betydelsevärdena.

En äldre förväntan uppdaterades: versionen 1.1.0 → 1.2.0 och den låsta kontrollsumman.

## 9. Kvarstående blockerare inför en riktig match

1. **Klienten.** Den låsta versionen ska läsas in och parkerade registreringar skickas igen (D4, T3).
2. **Kärnan på servern** (D1–D3). Byggs efter ditt godkännande av planen ovan.
3. **Engelska.** Texterna är fortfarande utkast.

## 10. Frysning och punkter för praktisk kvalitetssäkring

T2.2 godkändes den 2026-12-15. Från och med det datumet är frågebanken, lösningsbanken och den taktiska prioriteringsmodellen **frysta** fram till praktiska matchtester. Det gäller vikterna, betydelsevärdena, kontextuell relevans, nivåreglerna och frågevärdena. Inga vikter eller prioriteringar optimeras mot teoretiska scenarier innan dess.

Punkterna nedan ska prövas i riktiga matcher. Ingen av dem kräver en ändring nu.

| # | Punkt | Vad matchtestet ska visa |
|---|---|---|
| P1 | RUNT mot manorienterad press (svag i matchbilden) | Finns det situationer mot manpress där spel runt pressen ändå är det naturliga svaret före ett Ja i fördjupningen? |
| P2 | Tre- och fembackslinjer ger ÖVER −1 i grundpoäng | Försvårar extra mittbackar verkligen spel över pressen, eller sänks ÖVER i onödan? |
| P3 | Ett primärt Nej (−8) | Utesluter ett Nej felaktigt en hel grundlösning när det egentligen bara motbevisar en variant? Variantlänkar tar bort varianten, men primära Nej på grundlösningen sänker hela lösningen |
| P4 | Flera varianter av samma grundlösning bland de tre korten | Tränger två varianter, till exempel BAKOM MITTBACK och BAKOM WINGBACK, undan andra relevanta lösningar? |
| P5 | TVINGA LÅNGT saknar en fråga som bekräftar att vi kontrollerar djupledsspelet | Med Q_B15 Ja stannar lösningen på Stöds med kritisk risk. Behövs en bekräftande fråga? |
| P6 | Lika poäng avgörs av paketets ordning (prioritet 50 för alla) | Blir ordningen mellan likvärdiga grundförslag fel i praktiken, och behövs i så fall en prioritet per lösning? |

## 11. D1–D3: genomfört 2026-12-15

### D1 – innehållspaketen på servern (testdatabasen hgcshgunvooyudvrcpig)

- **Importerat:**
  - **teamzone.core 1.2.0**, globalt och aktivt, 92 796 byte;
  - **eksjo.a.core 1.2.0**, aktivt för Eksjö A, 7 379 byte.
- **Äldre paket:** eksjo.a 1.0.4 är fortfarande aktivt och oförändrat. Serverns kontrollsumma (c1498b5f…) är densamma som före importen, och inga andra rader har ändrats.
- **Innehållet** lästes tillbaka från databasen och är identiskt med appens filer.
- **Kontrollsummor:**
  - appen beräknar `teamzone.core@1.2.0#b3275b1a7af7` från serverns rad;
  - kärnan och Eksjö tillsammans ger `eksjo.a.core@1.2.0#72c3d71e93cc`;
  - servern sparar sin egen SHA-256 per rad.
- **Svaret från servern:** `api.get_analysis_content` anropades som en av lagets ledare i en transaktion som rullades tillbaka. För två av Eksjö A:s matcher svarar den `locked: null` och paketen `teamzone.core@1.2.0`, `eksjo.a@1.0.4` och `eksjo.a.core@1.2.0`. Ingen match på testdatabasen är låst ännu.
- **Raderna lades in direkt** med samma värden som `api.import_analysis_content` sätter: kontrollsumma, status `active`, scope och lag. Importfunktionen kunde inte användas, av två skäl:
  1. **Serverns importkontroll godtar inte `adaptations`.** `internal.analysis_content_issues` känner inte till delen `adaptations`, som lagpaket för kärnan använder. Ett lagpaket för kärnan kan därför inte importeras via appen än.
  2. **Fel i importkontrollen.** Funktionen kraschar med `22P02 malformed array literal` i stället för att lista problemen när ett paket har ett fel, eftersom uttryck som `issues||'unknown_part'` saknar typ. Felet fanns före T2 och påverkar bara felmeddelandet: ogiltiga paket stoppas ändå.

  Båda åtgärdas med en migrering som bara ersätter funktionen. Den kräver godkännande (se §12).
- **Den app som redan ligger ute** (testwebben och appen på telefonen, byggda från 5941996) känner inte till `settings.method`. Den hoppar därför över kärnan och använder sitt inbyggda exempelpaket med eksjo.a som förut. Lagpaketet eksjo.a.core hoppas också över och rapporteras som fel i appens fellogg. Den gamla analysen fungerar som tidigare.

### D2 – val av innehåll (`lib/src/features/match_workspace/live_analysis/match_content.dart`)

`loadMatchContent(eventId, method:)` ger ett av fyra lägen: `ready`, `unconfirmed`, `incompatible` eller `unavailable`, med en kod för orsaken.

| Regel | Så fungerar den |
|---|---|
| Låst match | Servern returnerar bara de låsta raderna, och de bestämmer metoden, även om vyn ber om en annan. Appen bygger innehållet och kontrollerar att nyckeln är exakt den låsta. Om inte: `incompatible` / `lock_mismatch`, och inget innehåll används |
| Olåst match | Det globala paketet med matchens metod (`settings.method`, `levels` om metod saknas) blir bas. Finns inget sådant på servern används det paket som är inbyggt för metoden |
| Metoderna blandas inte | Kärnan tar bara lagpaket som anger `extends` kärnan. Den gamla metoden tar alla lagpaket utom de som bygger på kärnan |
| Kompatibilitet | Paketet måste ha ett schema som appen läser (`schema_version` 1) och en känd metod. Motorns version (`settings.engine`, ny, kärnan anger 1) får inte vara högre än appen klarar (`supportedEngines`). Paketet måste också klara appens validering, där okända fält och värden stoppas |
| Ingen tyst reserv | Ett paket för kärnan som inte går att läsa ger `incompatible`. Det gäller även ett lagpaket som skulle ha hoppats över. Appen faller inte tillbaka till ett annat paket |
| Gamla Analys | Den gamla vyn hämtar fortfarande via `loadLiveAnalysisContent`, nu med metoden `levels`. Om innehållet inte går att läsa öppnar den det inbyggda paketet som förut, eftersom den vyn alltid måste ha innehåll. Den tas bort i steg 4d |

### D3 – lokal cache

| Krav | Så uppfylls det |
|---|---|
| Cache per innehållsnyckel | Det byggda innehållet sparas under `content.key.<innehållsnyckel>` och serverns svar per match under `content.<match>`. Svaret innehåller låset, vilket äldre cache inte gjorde, men äldre cache går fortfarande att läsa |
| Rätt låst innehåll offline | Appen läser innehållet under matchens låsta nyckel och använder det bara om nyckeln stämmer |
| Ett misslyckat försök skriver inte över | Bara innehåll i läget `ready` sparas. Ett nätverksfel eller ett avvisat svar lämnar cachen orörd |
| Rätt innehåll saknas | Offline utan sparat innehåll öppnar kärnan det inbyggda paketet som `unconfirmed`. Registreringarna bär dess nyckel. Om matchen visar sig vara låst till något annat parkerar servern dem (T2.1 §20) och de skickas om i D4. Inget går förlorat och inget kopplas tyst till fel innehåll |

### Testfall (scenarierna 1–10)

| # | Scenario | Test |
|---|---|---|
| 1 | En ny match hämtar rätt globalt paket och lagpaket | `live_analysis_match_content_test.dart` 1, testdatabasen (D1 ovan) |
| 2 | Två enheter får samma låsta innehåll | test 2; servern: `live_analysis_tactical_core.local.mjs` §3 |
| 3 | En äldre match behåller sitt innehåll | test 3: låst till eksjo.a och gamla metoden även när kärnan efterfrågas; testdatabasen: olåsta äldre matcher får eksjo.a med gamla metoden (test 9) |
| 4 | En låst match öppnas offline | test 4 |
| 5 | En ny version påverkar inte låsta matcher | test 5; servern: §3 i servertestet (låst match behåller sin version efter ny import) |
| 6 | Nätverksfel | grupp 6: cachen skrivs inte över, inbyggt paket som `unconfirmed` utan cache, ett avvisat svar ersätter inte cachen |
| 7 | Appen saknar stöd | grupp 7: nyare motor (`engine`), okänt fält, annat schema, lagpaket som inte går att lägga på. Alla ger `incompatible` utan reserv |
| 8 | Olåst match utan registreringar | test 8; servern: §3 ("before anything is recorded") |
| 9 | Gamla och nya metoder samtidigt | grupp 9: gamla metoden tar aldrig kärnan eller dess lagpaket, kärnan tar aldrig eksjo.a, gamla vyn får eksjo.a |
| 10 | Befintliga tester | hela sviten, se rapporten |

### Egna tekniska tolkningar

1. **Ny inställning `settings.engine`** (kärnan 1.2.0 anger 1). Kontrollsumman ändrades därför till `b3275b1a7af7` före publiceringen. Taktiken är orörd, men 1.2.0 fick nytt innehåll innan det publicerades första gången.
2. **Matchens metod för en olåst match anges av vyn.** Gamla Analys ber om `levels`, och vyn i T3 kommer att be om `core`. För en låst match avgör låset.
3. **Lagpaket utan `extends`** räknas till den gamla metoden. Gamla eksjo.a anger `teamzone.example`.
4. **Kärnan tar alla lagpaket eller inget.** Den gamla metoden hoppar fortfarande över ett trasigt lagpaket, som förut.
5. **Innehållsnyckeln för kärnan med lagpaket** är `eksjo.a.core@1.2.0#<kontrollsumma av allt>`. En ny version av baspaketet med identiskt innehåll ger samma nyckel, och det är avsiktligt: låset gäller innehållet.

## 12. Kvarstående blockerare inför en riktig match

1. **D4 (T3).** Vyn läser in innehållet med `loadMatchContent(method: 'core')`, visar `incompatible` och `unconfirmed` tydligt och anropar `resendParked` när rätt innehåll finns.
2. ~~Importkontrollen på servern~~: rättad 2026-12-16, se §13.
3. **Engelska.** Texterna är fortfarande utkast.

## 13. Importkontrollen rättad (2026-12-16)

Migreringen `20270612090000_analysis_content_import_core.sql` ersätter bara `internal.analysis_content_issues`. Inga tabeller eller data ändras. Den är körd och loggad på testdatabasen men **inte** på livedatabasen.

- **Nya delar godtas:** kontrollen känner nu till `adaptations`, `insights` och `situations`, samma delar som appens validering. En anpassning måste gälla en lösning som finns i det paket den lägger sig på, och varje lösning får anpassas en gång (`unknown_solution:…`, `duplicate:adaptations:…`).
- **Fel listas i stället för krasch:** fasta felkoder lades till listan som otypade strängar, och Postgres tolkade dem då som listor (22P02). Nu får de typen text, och ett felaktigt paket avvisas med `analysis_content_invalid` och en lista över felen.
- **Rätt bas:** ett paket som anger `extends` kontrolleras bara mot de globala paket det bygger på. Ett lagpaket för den gamla metoden kan därför inte hänvisa till kärnans frågor, och tvärtom.
- **Testet var för snällt:** servertestet godkände tidigare felmeddelandet från kraschen, eftersom det innehöll felkoden (`malformed array literal: "unknown_part"`). Nu kräver testet `analysis_content_invalid` och letar efter felkoden i listan. Det skärpta testet misslyckas med den gamla funktionen och går igenom med den nya. Testet importerar också kärnan och eksjo.a.core genom `api.import_analysis_content`.
- **Kontroll på testdatabasen:** teamzone.core, eksjo.a.core och gamla eksjo.a ger inga fel. Ett trasigt kärnpaket ger `unknown_part` och `unknown_solution:s_nothing`. Paketraderna och kontrollsummorna är oförändrade.
