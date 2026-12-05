# Beslutspaket 14 – paket, roller och rättigheter

**Status: beslutat av produktägaren 2026-12-04, med ändringar (se *Beslut* längst ned; där det skiljer gäller beslutstabellen före förslagstexten).** Underlag: beslutspaket 1 (IDD), 6 (BED), 11 (MFD), `docs/implementation/permissions-review.md`, `team-leader-permissions.md`, `role_and_situation_contract.md`, `contracts.md`, och databasens funktioner och tilldelningar (testdatabasen, läst 2026-12-03).

Paketet ersätter punkt 1–3 och 6 i `permissions-review.md`. Inget är byggt.

---

## Del A – Nuläge: paketen

### A1. Så fungerar det i dag

| Paket (nyckel) | Namn i appen | Vad som faktiskt spärras av paketet | Behörighet som också krävs |
|---|---|---|---|
| Grundappen | – | – (alltid på) | per funktion |
| `module.match_workspace` | Match | Matchplan, bilagor och tavlor i matchplanen, uppställning på plan, nyckeltalsknappar, matchlista | `match.plan` (skriva), `match.live` |
| `module.training` | Träning | Träningspass med block, övningsbibliotek, utvärdering, tavlor i passet, "Lägg i träningspass" från Tacticsboard | `training.plan` |
| `module.team_development` | Säsongsplanering | Säsong, perioder, block, lov/högtider, utvecklingsplan och spelprinciper, avstämningar, delning, **enkäter, spelarsamtal**, belastning (RPE) och skador | `development.manage` (enkäter, samtal) |
| `module.player_development` | IDP | **Ingen egen sida.** Öppnar bara belastning och skador (samma som Säsongsplanering) | – |
| `module.economy` | Styrelse & ekonomi | Ekonomi (bokföring), Reseersättning, Kontrakt | `economy.*`, klubbadmin |
| `webtool.tacticsboard` | Tacticsboard | Personligt abonnemang (39 kr/mån), säljs fristående | – |
| `webtool.tacticsboard_link` | Tacticsboard i TeamZone | **Används inte**: stängd, men tavlor i matchplan och träning fungerar ändå via modulerna | – |

Allt i Match, Träning, Säsongsplanering och IDP är `beta_open = true`, alltså öppet för alla klubbar. Styrelse & ekonomi sätts för hand (Eksjö). Det finns ingen köpknapp för moduler. Prisboken (`se.v1-draft`) har bara basplaner: Free 1 lag/25 personer, Small 199 kr (3/75), Medium 499 kr (10/250), Large 999 kr (30/750), Custom – inga modulpriser.

### A2. Problem

1. **IDP är ett tomt paket.** Det som byggts som "IDP del 1" (spelarsamtal) ligger under Säsongsplanering, liksom enkäter. `module.player_development` spärrar ingenting som syns. En klubb som köper "bara IDP" får ingenting.
2. **Säsongsplanering har blivit ett samlingspaket.** Planering (säsong, block, lov) och individdata (samtal, enkätsvar, skador, belastning) hänger ihop i samma köp och samma behörighet.
3. **Styrelse & ekonomi finns inte i modulkatalogen.** Det syns inte i Arbetsytor, har ingen beta-flagga och läses på två olika sätt:
   - Reseersättning och Kontrakt: `club_module_access` → efter avslut skrivskyddat (följer BED-05).
   - Ekonomi (bokföring) och Hem-kortet: gamla `entitlement_allows_write` → efter avslut **går ingenting att läsa**, vilket bryter mot BED-05 ("read-only, aldrig borta").
4. **Tacticsboard-kopplingens rättighet är död kod.** Beslutet BED-07 säger att kopplingen är en egen rättighet, men tavlor i matchplan och pass styrs i dag bara av Match- och Träningsmodulen.
5. **Spelaregenskaper (styrka/utveckling) ligger i grundappen och styrs av `team.roster.manage`.** Mallen *Lagledare* får alltså se och sätta bedömningar av spelarna, men *Assisterande tränare* (som saknar truppbehörighet) får det inte. Det är fel håll.
6. **Gränsen grund/modul är inte nedskriven någonstans samlat** för det som byggts efter MFD (medlemsregister, avgifter, styrelseregister, ledargrupper, turneringar, publicering, Min assistent).

---

## Del B – Förslag: paketen

### B1. Princip

- **Grundappen ska vara komplett för att driva ett lag och en klubb**: allt som rör *vem, när, var* och kommunikation. Den ska aldrig kännas som en demo.
- **Ett paket = ett tydligt arbete en viss person gör.** Tränaren planerar match, tränaren planerar träning, sportansvarig planerar säsongen, tränaren följer upp spelaren, kassören sköter pengarna.
- **Känsliga individuppgifter hör till ett paket och en egen behörighet**, inte till planering.
- **Allt med samma mekanism**: alla paket i `core.module_catalog`, alla läses med `club_module_access`.

### B2. Föreslagen indelning

| Område | **Bas** (gratis, kvot enligt prisbok) | **Match** | **Träning** | **Säsongsplanering** | **Spelarutveckling** (nu IDP) | **Styrelse & ekonomi** |
|---|---|---|---|---|---|---|
| Lag, trupp, ledare, titlar, kapten, spelarråd | ✔ | | | | | |
| Kalender, event, serier, kallelser, närvaro, export | ✔ | | | | | |
| Meddelanden, ledarnätverk, ledargrupper, möten | ✔ | | | | | |
| Klubb: medlemsregister, ansökningar, avgifter (utan betalning i appen), styrelseregister | ✔ | | | | | |
| Publicering, hemsida, publikt liveläge | ✔ | | | | | |
| Min assistent | ✔ (läser bara det man har) | | | | | |
| Uppställning som lista, enkelt matchläge, resultat | ✔ | | | | | |
| Tema/fokus/textplan för träning | ✔ | | | | | |
| Matchplan, uppställning på plan, nyckeltal, matchrapport | | ✔ | | | | |
| Formationer och uppställningsförslag | | ✔ (använder egenskaper om Spelarutveckling finns, annars bara positioner) | | | | |
| Träningspass, övningsbibliotek, utvärdering | | | ✔ | | | |
| Säsong, perioder, block, lov, utvecklingsplan, spelprinciper, avstämningar | | | | ✔ | | |
| Belastning (RPE) och lagets skadeläge | | | | ✔ | | |
| Spelarsamtal, individuella mål, självskattning | | | | | ✔ | |
| Spelaregenskaper (styrka/utveckling) | | | | | ✔ | |
| Enkäter | | | | ✔ (lagenkäter) | ✔ (svar på spelarens profil) | |
| Bokföring, reseersättning, kontrakt, (senare) betalning av avgifter i appen | | | | | | ✔ |
| Tavlor från Tacticsboard | | i matchplan | i pass | i perioder/principer | i mål | |

Enkäter blir kvar i Säsongsplanering (det är där de skapas), men svaren som visas på en spelares profil kräver Spelarutveckling eller behörigheten för känsliga uppgifter (se C3).

### B3. Försäljning (förslag att pröva, inte prissättning)

- **Fyra tränarpaket är för många att välja mellan för en ideell klubb.** Sälj dem som **Tränarpaketet** (Match + Träning + Säsongsplanering + Spelarutveckling) med möjlighet att köpa enstaka. Paketrabatt påverkar bara priset (BED-06).
- **Styrelse & ekonomi** säljs för sig; köparen är en annan person (kassör/ordförande).
- **Tacticsboard** säljs som förut som personligt abonnemang till enskilda tränare. **Beslut 2026-12-04:** en klubb kan dessutom köpa Tacticsboard för ett antal **lag**. Ett lag räknas som en användare, och alla ledare i ett lag med plats har Tacticsboard; ingen ledare behöver ett eget abonnemang. Klubben delar ut platserna till lag, inte till personer. Spelarna ser alltid låsta versioner gratis. Detta ersätter den separata kopplingsrättigheten `webtool.tacticsboard_link`.
- Betaperioden avslutas per paket genom att sätta `beta_open = false`; befintliga klubbar får en provperiod (BED-06) i stället för att tappa åtkomst.

### B4. Tekniska följder (små)

1. Lägg `module.economy` i `core.module_catalog` (titel *Styrelse & ekonomi*, `beta_open = false`).
2. Byt `entitlement_allows_write` mot `club_module_access` i `require_economy_actor` och `get_club_home_for_actor`, så att bokföringen blir läsbar efter avslut.
3. Flytta spelarsamtalen till `module.player_development` (byt `tdp_can_edit` mot en `idp`-kontroll) och ge IDP en sida i Arbetsytor.
4. Flytta spelaregenskaperna från `team.roster.manage` till den nya behörigheten för känsliga uppgifter (C3) och till Spelarutveckling.
5. Ersätt `webtool.tacticsboard_link` med klubbens Tacticsboard-platser per lag (antal platser på klubbens rättighet, och vilka lag som har plats). Ledarna i ett lag med plats får samma åtkomst som ett personligt abonnemang.

---

## Del C – Nuläge: roller och behörigheter

### C1. Så ser det ut

**Rollpaket** (`core.assignments.role_package`): `player`, `guardian`, `leader`, `club_functionary`, `member`.
- `member` (medlem i klubben, 2026-11-11) finns inte i rollkontraktet FND-04, som säger att okända rollvärden ska nekas.
- `club_functionary` ska sedan 2026-11-11 alltid vara klubbövergripande, men det finns fortfarande 10 aktiva funktionärsroller *på lag* med klubbreda behörigheter (testdatabasen). Det är dessa som ger felet att klubbkontexten "saknar" ekonomi.

**Behörigheter** (cirka 35 i bruk). Delas ut på fyra sätt:
1. Lagpanelen (12 lagbehörigheter, 5 mallar).
2. Klubbens behörigheter (fyra områden).
3. Styrelseposter, som **räknas fram** (inga rader) sedan 2026-11-13.
4. Saknar gränssnitt: `club.billing.manage`, `club.safeguarding.manage`, `message.moderate`, `club.referees.manage`, `club.referees.pay`.

**Titlar och uppdrag utan rättigheter:** kapten, vice kapten, spelarråd (bara en chatt), ledargruppsmedlem, styrelseansökan utan post.

**Plattform:** supportadministratör (utanför klubbarna).

### C2. Problem

1. **Mallar tillämpas inte av sig själva.** Titeln *Huvudtränare* föreslår en mall, men någon måste trycka Använd. Följd: ledare som inte kan publicera matchrapporter, eller saknar `development.manage` och därmed Säsongsplaneringens enkäter och samtal. I testdatabasen har 3 av 21 ledarroller `development.manage`.
2. **Standardmallen saknar spelarutveckling**, men Assisterande tränare har den. En ny ledare utan titel kan alltså mer i matchen än i utvecklingen.
3. **`club.memberships.manage` betyder "klubbadmin"** (227 ställen i SQL). Den ger register, lag, roller, behörigheter och lagpanelen överallt. Det går inte att ge någon bara registret.
4. **Två modeller för styrelsen**: posten ger rättigheter (framräknat), allt annat är tilldelningar. Det är rätt beslut för styrelsen, men gör det svårt att se "vem kan vad" på ett ställe.
5. **Känsliga uppgifter har ingen egen behörighet.** Spelarsamtal och enkätsvar följer `development.manage`; spelaregenskaper följer `team.roster.manage`. En ledare som är förälder till en spelare ser samtal om sitt eget barn.
6. **Det saknas en roll som ser alla lag** (sportchef, ungdomsansvarig). En funktionär ser vad/när/var i kalendern men kan inte öppna ett event, se närvaro eller lagens planering, utan att få hela lagpanelen.
7. **Laget kan bli utan förvaltare** av behörigheter – spärren finns bara för klubben.
8. **Klienten kan visa fel** efter en ändring tills kontexten laddas om.

---

## Del D – Förslag: roller

### D1. Princip

- **Grundroller med subroller** (produktägarens idé 2026-12-03, förslaget anpassat). Grundrollen avgör *var* man hör hemma och vilken vy appen visar; subrollen avgör *vad* man får göra genom sin mall. En person kan ha flera grundroller samtidigt.

  | Grundroll (`role_package`) | Nivå | Subroller (uppdrag med mall) |
  |---|---|---|
  | **Klubb** (`club_functionary`) | klubb, utan lag | Klubbadmin, Kansli/registeransvarig, Ordförande, Kassör, Sekreterare, Ledamot, Revisor, Ekonomiansvarig, Sportansvarig, Kommunikatör, Domaransvarig, Trygghetsansvarig |
  | **Ledare** (`leader`) | lag | Huvudtränare, Assisterande tränare, Lagledare, Målvakts-/fystränare, Ledare |
  | **Spelare** (`player`) | lag | Spelare, Kapten, Vice kapten, Spelarråd |
  | **Vårdnadshavare** (`guardian`) | barnets lag | Vårdnadshavare (agerar alltid för valt barn) |
  | **Övriga** (`member`) | klubb | Medlem, Volontär/funktionär vid event, (senare) Gäst |

  Vårdnadshavare hålls som egen grundroll och inte under Övriga, eftersom den alltid agerar *för ett utpekat barn* (IDD, FND-04) – det är en annan datamodell, inte bara andra rättigheter. Styrelseposterna är subroller under Klubb vars rättigheter följer av posten. Rollpaketen i databasen finns redan nästan så; inga fler grundroller införs, nya behov blir subroller.
- **Subrollen ger sin mall, men mallen går att justera** per person ("Anpassad"), så att en liten klubb inte behöver en subroll för varje kombination.
- **Titeln ger sin mall direkt.** När en titel med mall sätts får personen mallens behörigheter. Ändrar man en enskild ruta blir det "Anpassad" och titeln slutar styra. (Svarar på öppen fråga i `permissions-review.md`.)
- **Man ger bara det man själv har**, och både klubb och lag behåller alltid någon som förvaltar behörigheterna.
- **En sida per nivå**: *Lagets ledare* (lagpanelen) och *Klubbens roller* (allt på klubbnivå, inklusive de fem som i dag saknar gränssnitt). Styrelseposter visas där, låsta, med texten "följer av posten".

### D2. Lagets roller

| Titel (uppdrag) | Mall | Behörigheter |
|---|---|---|
| Huvudtränare | Huvudtränare | allt i lagpanelen + `player.sensitive` |
| Assisterande tränare | Tränare | event, kallelser, närvaro, logistik, träning, match, utveckling |
| Lagledare | Lagledare | trupp, event, kallelser, närvaro, logistik, matchläge, publicera |
| Målvakts-/fystränare | Specialisttränare | närvaro, träning, utveckling |
| Ledare utan titel | Ledare (standard) | som idag, utan `development.manage` (ROL-03 avslaget 2026-12-04) |
| Kapten, vice kapten | – | inga |
| Spelarråd | – | bara chatten med lagets ledare (ROL-08 avslaget 2026-12-04) |
| Spelare | – | egna kallelser, svar, egna mål och självskattning |
| Vårdnadshavare | – | som spelaren, för valt barn; IDP-insyn enligt ålder (parameter) |

**Ny behörighet `player.sensitive`** (*Känsliga spelaruppgifter*): spelarsamtal, enkätsvar per person, spelaregenskaper och skador per person. Ges av Huvudtränare-mallen, kan ges till andra. Regel i databasen: den som är vårdnadshavare till spelaren ser aldrig samtal och enkätsvar om just det barnet via sin ledarroll.

**`publication.manage` behövs inte för lagets egen matchrapport** – den följer `match.live`. Publicera gäller nyheter och lagets publika sida.

### D3. Klubbens roller

| Uppdrag | Behörigheter | Kommentar |
|---|---|---|
| Klubbadmin | `club.admin` (ny, ersätter `club.memberships.manage` som "allt") | register, lag, roller, behörigheter; minst en med konto (finns) |
| Registeransvarig / kansli | `club.register.manage` (ny) | registret och avgifter, inte behörigheter |
| Ordförande, kassör, sekreterare, ledamot, revisor | följer av posten (som idag) | |
| Ekonomiansvarig (utan styrelsepost) | `economy.read/post/approve` | löser "bokför utan att sitta i styrelsen" |
| Sportansvarig / ungdomsansvarig (ny) | `club.teams.read` (ny): öppna alla lags event, närvaro och delade planer; läsa Säsongsplanering | inga känsliga spelaruppgifter, ingen lagpanel |
| Kommunikatör | `publication.manage`, `club.messaging.manage` | |
| Domaransvarig | `club.referees.manage`, `club.referees.pay` | får gränssnitt |
| Trygghetsansvarig | `club.safeguarding.manage`, `message.moderate` | får gränssnitt |
| Fakturaansvarig | `club.billing.manage` | köper paket; normalt klubbadmin eller kassör |
| Medlem | – | ingen behörighet |

Styrelseansökan får ange post; posten (och dess rättigheter) börjar gälla när den godkänns i styrelseregistret med de vanliga godkännandena.

### D4. Plattform

Supportadministratör: att utse en ny supportadmin och att verkställa utan styrelsens godkännande kräver två supportadmins, och klubbens admins får en notis när supporten har gjort en åtgärd i klubben. Tvåstegsinloggning krävs inte nu.

### D5. Tekniska följder

1. Flytta de 10 lagbundna funktionärsrollerna till klubbnivå (migration), och räkna klubbbehörigheter över alla ens roller i klubben i kontexten.
2. Inför `player.sensitive`, `club.admin`, `club.register.manage`, `club.teams.read`. `club.admin` innebär de andra klubbbehörigheterna, så att befintliga kontroller av `club.memberships.manage` kan bytas stegvis.
3. Titel → mall direkt (trigger på `team_person_details`), utom när mallen är "Anpassad".
4. Lagspärr: varje lag behåller någon med `team.leaders.manage` eller en klubbadmin.
5. Klienten laddar om kontexten efter varje behörighetsändring.

---

## Beslut

| ID | Beslut 2026-12-04 | Utfall |
|---|---|---|
| PRD-01 | Grundappen omfattar allt i kolumnen *Bas* i B2. | Beslutad |
| PRD-02 | IDP byter namn till Spelarutveckling och får spelarsamtal, individuella mål, självskattning och spelaregenskaper. | Beslutad |
| PRD-03 | Säsongsplanering är ett paket man köper till, inte grundapp, och behåller planering, belastning, skador på lagnivå och enkäter. | Beslutad |
| PRD-04 | Styrelse & ekonomi läggs i modulkatalogen och läses som de andra paketen (skrivskyddat efter avslut). | Beslutad |
| PRD-05 | Tränarpaketen säljs både samlat (Tränarpaketet) och var för sig. | Beslutad |
| PRD-06 | Klubben köper Tacticsboard för ett antal lag. Ett lag räknas som en användare, och alla ledare i laget får Tacticsboard; inget eget abonnemang behövs. Ersätter `webtool.tacticsboard_link`. Personligt abonnemang finns kvar för enskilda tränare. | Beslutad med ändring |
| ROL-01 | Fem grundroller (Klubb, Ledare, Spelare, Vårdnadshavare, Övriga) med subroller enligt D1; `member` = Övriga skrivs in i rollkontraktet; Klubb bara på klubbnivå. | Beslutad |
| ROL-02 | En subroll (titel) ger sin mall direkt; ändrad ruta = Anpassad. | Beslutad |
| ROL-03 | Standardmallen får `development.manage`. | **Avslagen**: Spelarutveckling ges via Huvudtränare, Assisterande och specialisttränare |
| ROL-04 | Ny behörighet `player.sensitive` (Känsliga spelaruppgifter); den som är vårdnadshavare till spelaren ser aldrig samtal och enkätsvar om barnet via ledarrollen. | Beslutad |
| ROL-05 | Lagets matchrapport publiceras med `match.live`. | Beslutad |
| ROL-06 | `club.memberships.manage` delas i Klubbadmin (`club.admin`) och Kansli/registeransvarig (`club.register.manage`). | Beslutad |
| ROL-07 | Ny subroll Sportansvarig med `club.teams.read`: läser alla lags aktiviteter, närvaro, delade planer och säsongsplanering; inga känsliga uppgifter, inga ändringar. | Beslutad |
| ROL-08 | Spelarrådet får läsa lagets delade säsongsplan och spelprinciper. | **Avslagen**: spelarrådet har bara chatten |
| ROL-09 | Alla klubbehörigheter, även de som i dag saknar gränssnitt, hanteras på sidan *Klubbens roller*. | Beslutad |
| ROL-10 | Ny supportadmin och verkställande utan styrelsens godkännande kräver två supportadmins; klubbens admins får notis om supportens åtgärder. | Beslutad med ändring (ingen tvåstegsinloggning nu) |

## Öppna frågor

- PRD-06: pris per lagplats (produktägaren funderar). Upplägget avgjordes 2026-12-05, se nedan.
- PRD-05: priser för paketen och Tränarpaketet (prisboken har bara basplaner).

### PRD-06: lagplatser för Tacticsboard (avgjort 2026-12-05)

- Klubben köper ett antal lagplatser (en kvantitet i klubbens abonnemang). Klubbadmin väljer på sidan Klubb vilka lag som har en plats och kan flytta den mellan lag. Ersätter `webtool.tacticsboard_link`.
- Den som har en aktiv ledarroll i ett lag med plats har Tacticsboard (huvudtränare, assisterande, lagledare, specialisttränare). Spelare, vårdnadshavare och klubbroller (Sportansvarig, kansli, klubbadmin) får det inte via platsen; bara om de också är ledare i ett lag med plats. Inga personer räknas: en ledare i flera lag spelar ingen roll.
- Ledare med plats använder Tacticsboard fullt ut, även för egna tavlor. Spärren blir: eget abonnemang eller ledare i ett lag med plats (`internal.actor_has_tacticsboard`).
- Tavlor gjorda i lagets namn (match, träning, säsongsplan) tillhör laget. Egna tavlor stannar hos personen men blir skrivskyddade när platsen försvinner, som när ett personligt abonnemang går ut; ett eget abonnemang låser upp dem.
- Mjuk gräns: en plats täcker upp till 6 ledare. Över gränsen förlorar ingen tillgången, men klubbadmin får en notis och supporten ser laget i en lista. Villkoren säger att en plats gäller ett verkligt lag. Gränsen kan göras hård senare.
- En ledare med eget abonnemang vars lag får en plats får ett meddelande om att det egna abonnemanget kan sägas upp.
- Pris per lagplats sätts i prisboken.

## Ordning

1. PRD-04 och teknisk följd B4.1–2 (liten, rättar BED-05-felet). **Klart 2026-12-04:** migration `20270514090000_economy_package_in_catalog.sql` på test och live, appens ekonomisida skrivskyddad efter avslut (inte driftsatt).
2. ROL-02 och ROL-05 (små, tar bort de vanligaste "jag kan inte"-felen). **Klart 2026-12-04:** migration `20270515090000_title_template_and_match_report.sql` på test och live. När titlarna ändras får ledaren mallen titeln pekar på (ingen malltitel = standard), om behörigheterna inte är anpassade och den som ändrar själv har de rättigheter ändringen rör; annars föreslår panelen mallen som förut. Specialisttränarmallen fick `development.manage` (D2). Engångsrättning: ledare vars titel pekade på en mall som bara lägger till rättigheter fick den (2 huvudtränare på test, 2 på live); ändringar som tar bort rättigheter väntar till nästa titeländring. Matchrapporten publiceras med `match.live`. Test: `supabase/tests/title_template.local.mjs`. Appens texter ändrade, inte driftsatt.
3. ROL-01 med flytt av lagbundna funktionärer. **Klart 2026-12-04:** migration `20270516090000_club_role_club_level.sql` på test och live. De lagbundna funktionärsrollerna (10 på test, 2 på live) blev en klubbroll per person med samma klubbrättigheter; styrelseposter följde med. Lagrättigheter flyttades till personens ledarroll i laget; utan en sådan avslutades de (en testperson som är spelare i laget, loggat). Nya lagbundna funktionärsroller nekas. Den som skapar en klubb eller ett lag blir klubbadmin och väljer sin roll i laget: Huvudtränare, Assisterande tränare, Lagledare eller ingen (produktägaren 2026-12-04; styrelseposter erbjuds inte där, de börjar gälla först när styrelseregistret godkänt dem). Äldre appar: grundaren blir Huvudtränare, nya lag ger ingen roll. Varje kontext bär nu rättigheter från alla ens roller i klubben (klubbnivå, och lagnivå för kontextens lag utom i vårdnadshavarkontexter). `member` = Övriga står i rollkontraktet (`role_and_situation_contract.md`). Test: `supabase/tests/club_role_club_level.local.mjs`. Appen inte driftsatt.
4. PRD-02 + ROL-04 (Spelarutveckling och känsliga uppgifter, byggs ihop). **Klart 2026-12-04:** migration `20270517090000_player_development_sensitive.sql` på test och live. IDP heter Spelarutveckling och spärrar spelarsamtal, en spelares enkätsvar och spelaregenskaper (läsa med paketet, ändra bara när det inte är skrivskyddat). Ny rättighet `player.sensitive` (Känsliga spelaruppgifter) i ledarpanelen och i huvudtränarmallen. Ledare som såg samtal i dag (`development.manage` på laget) fick den (produktägaren 2026-12-04; 5 på test, 2 på live); lagledare utan utvecklingsrätt förlorar egenskaperna. Klubbadmin kan ge rättigheten utan att ha den, men klubbroller får den aldrig via klubbnivå. Ingen ser samtal, enkätsvar eller egenskaper om sig själv eller sitt eget barn. Utan rättigheten visar en enkät statistik och svaren utan namn. Laguppställning och formationer behåller `team.roster.manage`. Ny sida Spelarutveckling i Arbetsytor (spelarna med samtal och egenskaper). Inte byggt: individuella mål och självskattning; att uppställningsförslaget slutar använda egenskaper utan paketet spelar roll först när betan tar slut. Test: `supabase/tests/player_sensitive.local.mjs`. Appen inte driftsatt.
5. ROL-06, ROL-07, ROL-09 (sidan Klubbens roller). Delat i 5a och 5b (produktägaren 2026-12-04).
   - **5a klart 2026-12-04:** migration `20270518090000_club_admin_and_club_roles.sql` på test och live. `club.memberships.manage` heter `club.admin` (Klubbadmin) i alla funktioner, tilldelningar, appen och den publika webben (produktägaren 2026-12-04: hela bytet, inte bara en etikett). Ny `club.register.manage` (Kansli/registeransvarig) ger medlemsregistret och avgifterna, inte lag, roller eller behörigheter; `club.admin` innefattar den. Sidan heter Klubbens roller och har alla klubbrättigheter i grupper (Klubb, Kommunikation, Domare, Trygghet, Ekonomi), subroller som lägger till sina rättigheter, och styrelseposter låsta ("följer av posten"). En klubbadmin kan ge klubbrättigheterna utan att ha dem (på live hade ingen fakturering), men ekonomins rättigheter bara den som har dem, så att ingen admin kan attestera förbi styrelsen. Appar och webb från före bytet fick det gamla namnet som alias i `api.get_my_contexts` tills de driftsatts; aliaset togs bort 2026-12-05 (`20270522090000_drop_club_memberships_alias.sql`, test och live) sedan appen och den publika webben driftsatts. Test: `supabase/tests/club_admin_roles.local.mjs`. Appen och den publika webben inte driftsatta.
   - **5b klart 2026-12-04:** migration `20270519090000_club_teams_read.sql` på test och live. Ny klubbrättighet `club.teams.read` (Alla lag, läsa), given som subrollen Sportansvarig på Klubbens roller. Den öppnar alla lags aktiviteter i klubben (trupp, närvaro, förberedelse och uppföljning via `internal.actor_can_read_event`), planen laget delar och Säsongsplanering i läsläge (`internal.tdp_read_club`; `can_edit` kräver `development.manage` i laget). Den ändrar inget och ser inga känsliga spelaruppgifter: samtal, enkätsvar, egenskaper, skador och belastning per spelare kräver som förut `player.sensitive` eller `development.manage`. På sidan Klubb öppnar rutan Lagens säsongsplanering varje lags plan i läsläge, utan Enkäter och lagbelastning. Test: `supabase/tests/club_teams_read.local.mjs`. Appen inte driftsatt.
6. ROL-10 (supportens spärrar och notiser). **Klart 2026-12-04:** migration `20270520090000_support_two_admins_and_club_notices.sql` på test och live. Att utse en ny supportadmin och att verkställa en styrelseändring utan styrelsens godkännanden blir en förfrågan (`internal.support_approvals`) som en annan aktiv supportadmin godkänner eller avslår; den som frågade kan dra tillbaka den men inte godkänna den (`second_admin_required`). Undantag: så länge det bara finns en aktiv supportadmin får den utse den andra själv, eftersom ingen annan kan godkänna. Styrelseändringar väntar alltid på en andra. Att avbryta en styrelseändring och att utse eller ta bort en klubbadmin görs som förut av en. Supportsidan visar förfrågningarna under Supportadmins (`api.list_support_approvals`, `api.decide_support_approval`); appar från före ändringen skickar förfrågan utan att säga det. När supporten utser eller tar bort en klubbadmin eller verkställer eller avbryter en styrelseändring får alla med `club.admin` över klubben en notis (lista och push, `support.club_action.v1`), och Klubb visar Supportens åtgärder med motivering men inte vem i supporten (`api.list_club_support_actions`). Ingen tvåstegsinloggning. Appen och supportsidan inte driftsatta.
7. PRD-05/06 och slutet på betan, när priser är satta.
   - **PRD-06 lagplatser byggda 2026-12-05, utan betalning:** migration `20270523090000_tacticsboard_team_seats.sql` på test och live. Supporten sätter antalet lagplatser per klubb med motivering (`core.tacticsboard_club_seats`, Klubbar → klubben → Tacticsboard; översikt under fliken Tacticsboard med lag över 6 ledare). Klubbadmin ger lag en plats på Klubb → Tacticsboard för lagen (`core.tacticsboard_team_seats`); en plats ges bara när en är ledig (`no_free_seat`). Antalet = supportens platser + betalda (`club_entitlements.quantity` för `webtool.tacticsboard_link`, när betalningen kopplas på). Sjunker antalet behåller de lag som fick plats först sina, de andra väntar. `internal.actor_has_tacticsboard` = eget abonnemang eller aktiv ledare i ett lag med plats; `api.get_my_tacticsboard_access` ger `source: team` och `team_seats`. Lagets områden visar Tacticsboard när laget har plats (ersätter klubbens länk). Webtools startar ingen provperiod för den som har plats och säger till en betalande ledare att det egna abonnemanget kan sägas upp. Är kontot inte kopplat till någon klubb i TeamZone och Tacticsboard låst eller på provperiod, varnar Webtools att ledaren kanske loggat in med fel e-postadress och erbjuder att logga ut (på låst sida och kontosidan alltid, under provperioden går den att stänga). Att länka en tavla från Tacticsboard till lagets träning eller matchplan kräver Tacticsboard, eget eller via lagplats (produktägaren 2026-12-05; migration `20270525090000_link_boards_needs_tacticsboard.sql` på test och live). Bara nya länkar spärras; redan länkade tavlor sparas om, flyttas, tas bort och visas som förut. Appen säger till redan vid Länka tavla. Test: `supabase/tests/tacticsboard_team_seats.local.mjs`, `supabase/tests/tacticsboard_link_gate.local.mjs`. Kvar: betalningen (pris per lagplats), och notis till klubbadmin när ett lag går över 6 ledare (i dag syns det på sidan).

## Beslutshistorik

| Datum | Beslut | Beslutsfattare |
|---|---|---|
| 2026-12-03 | Förslag skrivet efter genomgång av kod, databas och dokumentation. | – |
| 2026-12-03 | Grundroller med subroller (produktägarens idé), med Vårdnadshavare som egen grundroll. | Produktägaren |
| 2026-12-04 | PRD-01–06 och ROL-01–10 avgjorda: ROL-03 och ROL-08 avslagna, PRD-06 och ROL-10 ändrade. | Produktägaren |
| 2026-12-05 | PRD-06 upplägg: lagplatser som klubbadmin fördelar, alla ledare i laget, egna tavlor tillåtna, mjuk gräns 6 ledare per plats, klubbroller får inte tillgång via platsen. Pris inte satt. | Produktägaren |
