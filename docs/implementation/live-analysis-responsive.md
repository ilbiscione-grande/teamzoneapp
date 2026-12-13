# Liveanalys – responsivt och adaptivt Matchläge

Status: förslag 2026-12-13, väntar på godkännande. Ingenting är byggt.
Prototyper: [live-analysis-responsive-prototype.html](live-analysis-responsive-prototype.html).
Bygger på [live-analysis-match-mode.md](live-analysis-match-mode.md) (M1–M5).

## 1. Granskning av nuvarande version

Skärmbilder togs av riktiga widgets (matchsidan i Live, med testdata och
riktiga typsnitt) i alla åtta storlekar. Testet `screenshots of Live at
eight sizes` i `test/match_live_analysis_ui_test.dart` tar dem igen. Det
körs bara med `--dart-define=SCREENS=<mapp>` och
`--dart-define=ICON_FONT=<materialicons-regular.otf>`.

| Storlek | Analys (Matchläge) | Rapportering |
|---|---|---|
| 360×640, 390×844 | Fungerar som avsett | Planläge, som förut |
| 844×390 (liggande mobil) | **Det andra spåret klipps.** Bara Vi har bollen syns, och De har bollen kräver rullning. | Fungerar |
| 768×1024 | Mobillayouten utdragen: spåren staplade, svaren i en lång rad, halva skärmen tom | Matchhuvudet, fasflikar, växeln och resultattavlan tar 300 px innan något kan rapporteras |
| 1024×768, 1280×800, 1366×768, 1920×1080 | Samma utdragna kolumn. Knappraden är sträckt över hela bredden. Matchbild, aktiva instruktioner och alternativ ligger bakom tryck fast det finns plats. | Tre rubrikrader: växeln, ett blått huvud med resultat och klocka, och sedan verktygsraden. Rapportering och analys kan aldrig ses samtidigt. |

## 2. Begränsningar i Match-modulen

1. **Rapportering och Analys är två flikar i en `IndexedStack`.** Bara en
   syns åt gången, även på en 1920 px skärm.
2. **Rapporteringen väljer layout efter fönstret, inte efter sitt eget
   utrymme.** `MediaQuery.sizeOf(context).width >= 720` avgör om den är
   bred, och `shortestSide < 600` avgör Planläge
   (`match_live_view.dart`). Lagd i en panel på 340 px i ett fönster på
   1366 px skulle den tro att den är bred. Det måste bli `LayoutBuilder`
   eller en `MediaQuery` med panelens storlek.
3. **Resultat och klocka visas två gånger på bred skärm,** i
   rapporteringens huvud och i analysens topprad.
4. **Matchläget har bara en regel för storlek** (under 480 px höjd visas
   ett spår). Bredden används inte alls.
5. **Fördjupat har egen bredd-logik** (två kolumner från 840 px) som inte
   delar något med Matchläget.
6. **Ett byte av layout får inte tappa något.** Om rapportering och
   analys flyttas mellan flik och panel när fönstret ändrar storlek,
   byggs widgetarna om från början. Det tappar sådant som är halvskrivet,
   en öppen flervalsfråga eller rapporteringens räknare. Båda måste ha en
   `GlobalKey` så att samma tillstånd följer med till den nya platsen.

## 3. Principer

- **Samma analys överallt.** En motor, en kontroller, samma komponenter
  (`MatchTrack`, `MatchActive`, `MatchRecommendation`, knappraden). Bara
  placeringen ändras. Inga funktioner kräver en viss skärm.
- **Ytan styr, inte enheten.** Besluten tas på den yta analysen faktiskt
  har (`LayoutBuilder`): bredd och höjd delas med textskalningen, så att
  stor text ger samma layout som en smalare skärm. Delad skärm,
  vikbara enheter och ett fönster som ändrar storlek följer av det.
- **Större skärm ger inte mer att göra.** Fortfarande högst två frågor
  och en rekommendation. Extra plats används för sådant som annars
  ligger bakom ett tryck: matchbilden, aktiva instruktioner, senaste
  utvärdering, alternativ, tidigare beslut och händelser.
- **Fasta platser.** Vi har bollen står alltid till vänster eller överst
  och De har bollen till höger eller under. Den aktiva instruktionen har
  en fast plats ovanför rekommendationen, så en ny rekommendation flyttar
  inte instruktionen. Ett svar byter bara frågan i sitt eget spår.
- **Ingen text klipps.** Frågor, instruktioner och förutsättningar radbryts
  i stället. Om höjden inte räcker får en panel rulla, men aldrig
  knappraden eller utvärderingsknapparna.

## 4. Layouter (se prototyperna)

Gränserna gäller den effektiva ytan, alltså bredd delad med textskala.

| Yta | Matchläge | Rapportering |
|---|---|---|
| Bredd < 600 | Som i dag: spår över spår, mittrutan fast ovanför knappraden. | En egen flik. Analysraden kan slås på. |
| Bredd ≥ 600 och höjd < 480 (liggande mobil) | Tre kolumner: Vi har bollen, De har bollen, mittrutan. Resultat och klocka flyttar upp i huvudet, och knappraden blir lägre (46 px). | En egen flik. |
| 600–1023 (stående surfplatta) | Spåren sida vid sida, matchbilden som en rad, aktiv instruktion och rekommendation sida vid sida ovanför knappraden. | En egen flik. Analysraden kan slås på. |
| ≥ 1024 | Mitten: matchbilden och spåren sida vid sida. Höger (340–420 px): aktiv instruktion, rekommendation, andra lösningar och tidigare beslut. | **En panel till vänster (340–400 px)** med resultattavla, mål, händelseknappar och de senaste händelserna. Den slås av och på med ▤ i huvudet. Den är på från 1280 px och av under det, där samma knapp slår på den. |
| ≥ 1024 med panelen på och mindre än 1280 kvar | Spåren över varandra i en kolumn bredvid panelen (som på surfplattan med panel i prototypen). | Panel. |

**Matchhuvudet på bred skärm** är en rad: bakåt, "P2012 – Yesterday
United", resultat, klocka med start och paus, ▤ rapportering, läge och
meny. Analysens topprad visar då inte resultat och minut en gång till.
Datum, fasflikar och föregående och nästa match ligger i menyn under
matchen, som på mobilen i M4.

**Fördjupat** använder samma ram: rapporteringspanelen till vänster,
Fördjupats nuvarande två kolumner till höger. Inget annat ändras i
Fördjupat.

## 5. Kombinerad rapportering och analys

- Panelen är den befintliga rapporteringen (`_MatchLiveView`) i ett
  smalt läge, inte en ny rapportering. Den har samma kö, klocka,
  offline och behörigheter. Räknare, skottkarta och Planläge nås som
  förut, i panelen eller i den hela fliken.
- **Utan flikbyte** kan man registrera en observation (spåren), en
  händelse (panelen) och utvärdera en instruktion (höger). Ett tryck på
  en händelse som behöver mer, till exempel ett byte, öppnar samma ark
  som i dag, ovanpå.
- Med panelen dold får en analytiker hela bredden. Rapporteringen finns
  då kvar bakom ▤.
- På stående surfplatta och mobil är det som i dag: växeln och
  analysraden.
- Två ledare på olika enheter (en telefon i Matchläge, en laptop med
  panelen) delar allt via samma synk, precis som i dag.

## 6. Genomförande (efter godkännande)

| Steg | Innehåll | Test |
|---|---|---|
| R1 | `LiveLayout`: en enda funktion som räknar fram layouten ur ytan och textskalan (compact, short, medium, wide, wide+panel). `GlobalKey` för rapportering och analys. | Enhetstest av alla gränser, och att tillståndet följer med vid storleksbyte |
| R2 | Matchläge: liggande mobil i tre kolumner och 600–1023 med spåren sida vid sida. | Widgettest i 844×390 och 768×1024 |
| R3 | Matchläge ≥ 1024: mitten och höger med matchbild, andra lösningar och tidigare beslut. | Widgettest i 1024×768, 1280×800, 1366×768 och 1920×1080 |
| R4 | Rapporteringspanelen: rapporteringen väljer layout efter sitt eget utrymme. Panel och ▤, ett matchhuvud på bred skärm. Fördjupat i samma ram. | Händelse i panelen och svar i spåret i samma test, rapporteringskön oförändrad |
| R5 | Verifiering: alla åtta storlekar och storleksbyte mitt i match, med skärmbilder från testmatchen på test.teamzoneapp.se och telefonen. | Manuellt och skärmbilder |

Inga migreringar behövs. Inget ändras i motor, poster eller synk.

## 7. Testning

Automatiskt, i alla åtta storlekar (360×640, 390×844, 844×390,
768×1024, 1024×768, 1280×800, 1366×768, 1920×1080), också med
textskala 1,3:

- inget overflow och ingen klippt text i spår, instruktioner eller
  förutsättningar
- svars- och utvärderingsknappar minst 48 px höga
- ett svar och en utvärdering kan göras utan rullning i Matchläge
- en ändrad fönsterstorlek mitt i en flervalsfråga och mitt i en
  rapportering tappar inget
- med panelen: en händelse och ett svar efter varandra, utan flikbyte
- två enheter: en smal och en bred, samma match, båda ser varandras svar

Manuellt i en öppnad testmatch på test.teamzoneapp.se: webbläsaren dras
från 360 till 1920 px under pågående match, på telefonen i stående och
liggande läge, och på en surfplatta om en finns. Skärmbilderna läggs i
det här dokumentet.

## 8. Att godkänna

1. Brytpunkterna i avsnitt 4 (600, 1024, 1280, och höjd 480).
2. Rapporteringspanelen till vänster från 1024 px, på som standard från
   1280 px.
3. Den aktiva instruktionen på en fast plats ovanför rekommendationen,
   på alla storlekar. På mobil gäller det när båda visas: då är
   rekommendationen en rad, som i dag.
4. Ett matchhuvud på bred skärm med resultat och klocka, där fasflikarna
   flyttar in i menyn under match.
