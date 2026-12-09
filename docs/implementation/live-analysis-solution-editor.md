# Liveanalys 2.0 – egna lösningar (plan)

Status: E1–E6 byggda 2026-12-09 (besluten i §7 godkända av användaren som föreslaget). Bygger på
[live-analysis-2.md](live-analysis-2.md) (steg 4b: paketlager och import).

## 1. Mål

En tränare ska kunna skapa egna lösningar och skriva om befintliga i
appen, utan JSON. Lösningarna sparas i lagets (eller klubbens) paket och
föreslås i kommande matcher precis som TeamZones egna: med träffprocent,
under rätt rubrik, med utvärdering och erfarenhetsbank.

## 2. Så fungerar det i dag

- Under match: **Anpassa och välj** (skriver om kommando/instruktion för
  ett beslut) och **Egen instruktion** (område + egen text). Gäller bara
  den matchen; blir aldrig ett förslag igen.
- Varaktigt: exportera paketet som JSON, redigera, importera under
  Match → Analysinnehåll. Lagen läggs i ordningen TeamZone ← klubb ← lag;
  samma id ersätter, nytt id läggs till (`content_merge.dart`).
- Rättigheter (migrering 20270528090000): lag = `match.plan`, klubb =
  `club.admin`, global = supportadmin. Läsa: `match.analysis`,
  `match.plan`, `club.teams.read`, `club.admin`.
- En match låses till paketversionen den startade med.

## 3. Grundidé

Editorn är ett formulär ovanpå den import som redan finns. Varje
sparning bygger en ny version av lagets paket (patchversion +1) och
skickar den med `api.import_analysis_content`. Ingen ny tabell och ingen
ny migrering behövs.

- **Ny lösning:** läggs till i lagets paket med ett eget id
  (`resp.team.<kort-namn>-<4 tecken>`).
- **Skriv om:** lösningen kopieras till lagets paket med **samma id**, så
  den ersätter TeamZones/klubbens. Samma id betyder att träffprocent,
  beslut och erfarenhetsbank fortsätter att höra ihop. `version` på
  lösningen räknas upp.
- **Återställ:** den omskrivna tas bort ur lagets paket; den under syns
  igen.
- **Dölj:** en lösning från TeamZone eller klubben som laget inte vill
  ha. Nytt fält `"hidden": true` på en lösning (schema, validering,
  motor hoppar över den). Läggs i lagets paket med samma id.
- **Finns inget lagpaket** skapas ett med bara `responses` (nyckel
  `<klubb>.<lag>`, version 1.0.0).

Gäller från nästa match: en pågående match behåller sin låsta version.
Det står i editorn när man sparar.

## 4. Formuläret

Skrivet för en tränare, inte en innehållsredaktör. Bara svenska fält;
den engelska texten sätts lika (paketformatet kräver båda).

| Fält | Hur | Blir i paketet |
|---|---|---|
| Spelfas och område | Knappar, grupperade under De har bollen / Vi har bollen / … | `area` |
| Kommando | Kort, versaler, max ~20 tecken | `command` |
| Namn | En rad | `name` |
| Instruktion | Några meningar | `instruction` |
| Varför (valfri) | En rad | `why` |
| **Bygger på** | Välj fråga ur paketets frågor (per spelfas), tryck på svaren som passar – samma svarskort som i analysen | `requires` (väger 2) |
| **Bekräftas av** (valfri) | Samma väljare | `verify` (väger 1) |
| **Passar inte om** (valfri) | Samma väljare | `blocks` |
| Risk (valfri) | En rad | `risks` |
| Utvärdering | Standardval: Fungerar / Delvis / Fungerar inte, plus en egen rad | `evaluate` |

**Förhandsvisning** överst: kortet som det ser ut i analysen (kommando,
rubrik, färg) och en rad "Visas när: kort uppspel + spelväg kanten".

**Kontroller innan sparning** (samma validering som importen, med
tränarspråk):
- Minst ett "Bygger på", annars visas den aldrig.
- Inget svar både i "Bygger på" och "Passar inte om" (kan aldrig visas).
- Kommandot finns inte redan i laget (förväxling vid sidlinjen).
- Varning om en annan lösning bygger på exakt samma svar.

## 5. Var det finns

- **Match → Analysinnehåll → Lösningar:** lista per spelfas med märken
  *TeamZone*, *klubbens*, *lagets*, *omskriven*, *dold*. Knappar: Ny
  lösning; per rad Skriv om / Återställ / Dölj / Visa.
- **I lösningsarket under match:** "Skriv om för laget" (kräver
  `match.plan`). Öppnar editorn ifylld; sparningen gäller nästa match.
- **Efter match:** en egen instruktion i genomgången får "Spara som
  lösning". Editorn fylls med området, texten och de svar som gällde när
  beslutet togs (som förslag till "Bygger på").
- **Klubbnivå:** samma editor med nivåväxel Laget / Klubben för den med
  `club.admin`. Klubbens lösningar syns för alla lag i klubben.

## 6. Steg

| Steg | Innehåll | Klart när |
|---|---|---|
| E1 | `hidden` i schema, validering och motor; ren Dart-modell som bygger en lösning från formulärdata och lägger till/ersätter/tar bort den i lagets paket med versionsökning; id-generering | Tester: ny, skriv om (samma id), återställ, dölj, nytt lagpaket, versionsökning, validering |
| E2 | Lösningslistan i Analysinnehåll med märken och Återställ/Dölj/Visa; sparning via import; konflikt (någon sparade samtidigt) → läs om och försök igen | Widgettester inkl. rättigheter (läsare ser, men kan inte ändra) |
| E3 | Formuläret med frågeväljare, förhandsvisning och kontroller | Widgettester, liten telefon och liggande |
| E4 | "Skriv om för laget" i lösningsarket | Test: pågående match oförändrad, nästa match får den nya |
| E5 | "Spara som lösning" från egen instruktion efter match | Test: förifyllt område, text och svar |
| E6 | Klubbnivå (nivåväxel) | Test: klubbens lösning syns i lagets analys, lagets går före |

E1–E3 ger det viktigaste (egna och omskrivna lösningar). E4–E6 kan vänta.

## 7. Beslut att ta

1. **Gäller från nästa match** (förslag), inte i pågående match – annars
   bryts låsningen av paketversion.
2. **Bara svenska** i formuläret; engelska sätts lika (förslag).
3. **Rättigheter som importen:** lag = `match.plan`, klubb =
   `club.admin` (förslag).
4. **Dölja TeamZones lösningar** per lag (förslag: ja).

## 8. Byggt (E1–E3, 2026-12-09)

- `solution_draft.dart`: formulärets data, läst ur en lösning och
  tillbaka. Villkor formuläret inte kan visa (any/all/not, markeringar)
  behålls orörda. Standardutvärdering: Det blev bättre / Ingen tydlig
  förändring / Det blev sämre. Kontroller: område, kommando, namn,
  instruktion, minst ett Bygger på, svar som både krävs och stoppar,
  kommando som redan används; varning vid samma svar som en annan.
- `solution_layer.dart`: lägg till, skriv om, ta tillbaka, dölj, visa;
  varje ändring höjer patchversionen; nytt lagpaket `team.<lag-id>`.
- `content_solutions_view.dart`: Analysinnehåll → Lösningar, per
  spelfas, med märken; åtgärdsark per rad för den med rätt att planera
  matchen; sparar via `api.import_analysis_content`; versionskrock → läs
  om och be om nytt försök.
- `solution_form.dart` + `solution_answer_picker.dart`: formuläret med
  förhandsvisning och Visas när; frågor per område, svar som chips (utan
  Oklart/Annat). Flerradiga fält växer i stället för att skrolla själva
  (annars tar de svepet som var menat för formuläret).
- `hidden` i schema, validering, modell och förslag.
- Tester: `live_analysis_solution_draft_test.dart` (11),
  `live_analysis_solution_editor_test.dart` (5, varav en på liten
  telefon).
- Ingen migrering.
- Rättelse efter test (2026-12-09): en egen lösning (Ensam press) sparades inte. Formuläret stängdes innan sparningen, så ett fel efteråt syntes bara som en kort rad och lösningen var borta. Nu sparar formuläret själv, stänger först när det gick och visar annars felet med texten kvar. Textfälten stoppar vid paketets gräns (kommando 24, övriga 300 tecken); en längre instruktion gick tidigare igenom formuläret men stoppades av paketkontrollen. Kontrollfel loggas.

### E4–E6 (2026-12-09)

- Läsning och sparning av en nivås lösningar ligger i `team_solution_store.dart` (`TeamSolutionStore`), som listan, lösningsarket och efteranalysen delar.
- **E4:** lösningsarket under match har knappen "Skriv om för laget (från nästa match)" för den med `match.plan` (samma som får besluta). Den läser lagets nivåer som servern har dem just då, inte matchens låsta innehåll, så omskrivningen bygger på det som gäller nästa match. Den pågående matchen behåller sin låsta version.
- **E5:** en egen instruktion i efteranalysen får "Spara som lösning". Formuläret fylls med området, kommandot, texten och som Bygger på de svar som gällde i områdets frågor när beslutet togs (Oklart och Annat räknas inte). Fanns inga svar i området tas alla svar som fanns med i beslutets bild (högst 12). Tränaren rensar sedan bort det som inte ska krävas.
- **E6:** listan har växeln Laget/Klubben för den med `club.admin`. Klubbens paket får nyckeln `club.solutions`. Klubbens lösningar ligger under lagets och märks *Klubbens* i laget; laget kan skriva om eller dölja dem för sig. Avvikelse: har klubben flera aktiva paket ändrar växeln det första; i dag finns högst ett.
- Ingen migrering: servern tog redan emot klubbpaket (steg 4b).

## 9. Risker

- Egna lösningar med "Bygger på" som sällan besvaras syns aldrig – därför
  förhandsvisningens "Visas när" och varningen.
- Många egna lösningar trängs med TeamZones inom `max_solutions` (5);
  sorteringen är träffprocent först, så en lagets lösning går inte före
  bara för att den är lagets.
- Livedatabasen saknar migreringarna för Liveanalys 2.0; editorn följer
  samma väg som resten till produktion.
