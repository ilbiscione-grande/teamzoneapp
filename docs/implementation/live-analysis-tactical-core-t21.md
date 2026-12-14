# Liveanalys – taktisk kärna T2.1: plan och modell

Underlag: specifikationen "TeamZone Live Analysis – T2.1" (2026-12-14),
T2 i `bfa0849` och granskningsunderlagen
[`live-analysis-tactical-core-review.md`](live-analysis-tactical-core-review.md),
[`-package.md`](live-analysis-tactical-core-package.md) och
[`-walkthrough.md`](live-analysis-tactical-core-walkthrough.md).

Ingen T3, inget nytt gränssnitt, ingen produktion, ingen ny grundlösning eller
variant, ingen destruktiv migrering.

## 1. Vad i T2 som ändras (§27 steg 2)

| T2 | Problem | T2.1 |
|---|---|---|
| Två grundobservationer gav "Stöds" | Ingen konkret observation bakom | Grundobservationer ger bara Grundförslag; fler höjer bara rangen |
| Rekommenderad krävde en `prerequisite`-länk | Nästan allt blev "villkorad" | Rekommenderad = konkret Ja av rätt slag + lösningens egna krav + inget hinder |
| `conditional`-flaggan | Generell etikett | Borttagen; konkret `check`-text bara när en krävd förutsättning är okänd |
| Varje risk spärrade Rekommenderad | En hanterbar risk diskvalificerade | Risk har en allvarlighetsgrad: hanterbar, situationsberoende eller kritisk |
| Redundansavdrag −12 efter primärt Ja | Q_A13 Ja trängde undan Q_A01 | Avdrag bara för frågor med samma `topic` (verklig överlappning) |
| Grundpoäng summerades | 4+1 och Centralt trängde undan långt uppspel | Kontextuell relevans (`fits`) sorterar före poäng |
| Svar att kontrollera igen räknades halvt | Inaktuellt stöd kunde välja variant | De räknas inte alls, utan finns bara kvar som historik |
| Låsning på `key@version` | Två appbyggen kan ha olika innehåll under samma namn | Nyckeln får en kontrollsumma av innehållet: `key@version#hash` |
| Avvisad registrering togs bort ur kön | Data försvann vid versionskonflikt | Den parkeras i kön, visas som konflikt och skickas igen när versionen stämmer |

## 2. Kontextuell relevans (§4–5, steg 3)

Varje lösning får en lista `fits` med poster som
`{question, on, fit: primary | weak | contradicts}`. Frågan är alltid en
grundobservation, till exempel uppspelstyp, presstyp eller presshöjd.
Lösningens klass i den aktuella matchbilden:

1. **contradicts**: en motsägande observation gäller.
2. **weak**: en försvagande observation gäller.
3. **primary**: en observation som lösningen är avsedd för gäller.
4. **neutral**: inget av ovanstående.

Ett aktuellt primärt Ja i fördjupningen lyfter klassen ett steg (motsägande → svag, svag → neutral). Det är vad som "kan göra den relevant trots matchbilden".

## 3. Lösningens ordning (§5.4)

Lösningarna jämförs i den här ordningen:

1. Hinder sist.
2. Motsagd matchbild.
3. Nivå: Rekommenderad, Stöds, Grundförslag.
4. Primärt stöd i fördjupningen.
5. Kontextuell klass.
6. Poäng (grund + fördjupning − risk + erfarenhet ±2).
7. Prioritet.
8. Id.

Erfarenhet påverkar därmed bara poängen inom samma nivå och klass. Den kan aldrig lyfta en lösning förbi en mer relevant.

## 4. Nivåer (§6–7, steg 5)

- **Grundförslag**: bara grundobservationer.
- **Stöds av observationer**: ett aktuellt positivt svar i fördjupningen (ett primärt Ja eller Ibland, eller ett sekundärt Ja).
- **Rekommenderad** kräver allt detta:
  - ett aktuellt **primärt Ja** vars funktion är *möjlighet* eller *variant*, eller som lösningens `recommend_requires` uttryckligen kräver;
  - att alla frågor i `recommend_requires` (per lösning eller per variant) är besvarade med Ja;
  - inget hinder, ingen kritisk risk och ingen motsägelse;
  - att matchbilden inte motsäger lösningen.
- **Situationsberoende**: det primära stödet är bara Ibland, eller en förutsättningsfråga är Ibland. Svaret ger då Stöds, aldrig Rekommenderad. Samma svar ger alltid samma nivå.

## 5. Frågans funktion och informationsvärde (§9, steg 4)

Varje länk får en `function`: `identify`, `deepen`, `opportunity`,
`prerequisite`, `risk` eller `variant`. Utan angiven funktion gäller länktypens standard:

| Länktyp | Standardfunktion |
|---|---|
| Primärt stöd | möjlighet |
| Sekundärt stöd | fördjupande |
| Variant | variant |
| Förutsättning | förutsättning |
| `limits` och `risk` | risk |

Frågan kan också ha en `topic`, som markerar verklig överlappning.

Frågans värde är regelvikterna (matchbilden) plus följande:

- **Nytta för en relevant lösning**: +4, +2 till om lösningen ligger bland korten, +1 för en sekundär länk.
- **Komplement**: +3 när lösningen redan har ett aktuellt Ja från en fråga med en *annan* funktion.
- **Kontroll**: +6 för en förutsättnings-, risk- eller hinderlänk till ett kort som har minst Stöds, eller för en fråga som ett kort på nivån Stöds kräver (`recommend_requires`).
- **Kan inte ändra beslutet**: −6 för en möjlighets- eller fördjupningsfråga om en lösning som redan är rekommenderad (en annan variant räknas fortfarande).
- **Överlappning**: −12 när en fråga med samma `topic` redan har ett aktuellt Ja eller Nej.
- **Sänkt lösning**: −3 när ett primärt Nej har sänkt lösningen.
- **Spridning**: −8 per redan vald fråga om samma lösning och variant.

Högst 4 frågor per spår, och en fixerad fråga ligger kvar.

## 6. Risk och hinder (§8)

- En `risk`-länk har en allvarlighetsgrad:
  - `manageable`: hanterbar, med en kompletterande instruktion som `note`;
  - `situational`: situationsberoende;
  - `critical`: kritisk.
- Endast en kritisk risk spärrar Rekommenderad. En hanterbar risk drar −2 poäng och visas med sin hantering.
- Ett hinder (`limits`) betyder att lösningen aldrig är förstahandsval.
- När ett hinder och en bekräftande observation gäller samtidigt markeras **motsägelse**. Båda frågorna lyfts fram för omprövning, och hindret ligger kvar.
- Ett svar som ska kontrolleras igen räknas inte. Hinder och stöd gäller alltså bara den aktuella matchbilden.

## 7. Avsikt (§15)

En länk kan ha `intent`: `change`, `reinforce`, `maintain` eller `exploit`. Kortet tar avsikten från den starkaste aktuella länken.

- Q_B07 Ja ger STÄNG MITTEN avsikten *bibehålla*.
- Q_B09 Ja ger FÄLLA MITTEN avsikten *utnyttja*.

Utan en observation anges ingen avsikt.

## 8. Konflikter med tidigare beslut (steg 6)

- **Godkännande punkt 7 (2026-12-14), "Ett Ja … får inte automatiskt innebära att lösningens kritiska förutsättningar är uppfyllda":** står kvar. Rekommenderad betyder nu "motiverat förslag" och bekräftar inte förutsättningen. Förutsättningen visas fortfarande på kortet.
- **Godkännande punkt 3, "Ett Ja kan göra ytterligare frågor om samma möjlighet överflödiga":** gäller nu genom `topic` och avdraget "kan inte ändra beslutet", inte för alla frågor om samma lösning.
- **Paket 1.0.0:** har aldrig låsts till någon match (testdatabasen har 0 lås) och har aldrig byggts in i någon app. Det ersätts därför av 1.1.0 i samma fil. Från 1.1.0 skyddar ett test den släppta versionen: innehållets kontrollsumma är registrerad, så en ändring utan ny version stoppas.

## 9. Teknisk plan (steg 7)

1. Innehåll (`tool/live_analysis/core_content.mjs`, `core_package.mjs`):
   - Q_A31 och Q_B37;
   - `fits`, `recommend_requires`, `check`, risker med allvarlighetsgrad, `function`, `topic` och `intent`;
   - rättade länkar enligt §10 och §14;
   - Eksjös texter enligt §16;
   - en markering att engelskan bara är ett utkast;
   - version 1.1.0.
2. Validering av allt nytt (referenser, tillåtna värden, att `recommend_requires` pekar på en fråga som är länkad till lösningen).
3. Motorn: `core_solutions.dart`, `core_questions.dart` och förklaringsfälten.
4. Klienten: kön parkerar `content_version_conflict`, låsnyckeln får en kontrollsumma, och ett återförsök med samma id ger ingen dubblett.
5. Tester 1–18, generaliseringstester och uppdaterade förväntningar.
6. Granskningsunderlag:
   - paketet;
   - motorn;
   - genomgången svar för svar;
   - före och efter;
   - ändringsloggen;
   - testresultaten.

---

# Granskningsunderlag T2.1

Underlaget består av sex leveranser:

1. **Paketet:** [`live-analysis-tactical-core-package.md`](live-analysis-tactical-core-package.md), genererat från `tool/live_analysis/core_content.mjs`. Det innehåller:
   - alla 75 frågor och 24 lösningar med 19 varianter;
   - varje koppling med frågans funktion, en risks allvarlighetsgrad, avsikt och svar;
   - kontextuell relevans per lösning;
   - Rekommenderas först när, Att kontrollera och Eksjö per variant.
2. **Motorn:** avsnitt 10 nedan.
3. **Genomgången svar för svar:** [`live-analysis-tactical-core-walkthrough.md`](live-analysis-tactical-core-walkthrough.md), genererad från motorn av `test/live_analysis_core_probe_test.dart`. Den innehåller:
   - de sex scenarierna, de nya scenarierna (§23) och tio matchbilder som inte användes vid inställningen;
   - för varje steg varför frågorna föreslås, nivå och varför för korten, och vad som ändrades.
4. **Före och efter:** avsnitt 11.
5. **Ändringsloggen:** avsnitt 12, med egna tolkningar för sig i 12.2.
6. **Testresultat:** avsnitt 13.

## 10. Motorn: reglerna i ordning

Allt finns i `lib/src/features/match_workspace/live_analysis/`: `core_solutions.dart`
för lösningar och `core_questions.dart` för frågor.

### 10.1 Lösningar

För varje lösning, och för varje variant med eget aktuellt stöd:

1. **Aktuella svar.** Svar som ska kontrolleras igen efter en ändrad matchbild (`recheck`) räknas inte alls. De sparas i `stale` som historik och kan aldrig bekräfta, välja variant eller upphäva ett hinder (§17).
2. **Relevant** blir lösningen om en grundobservation aktiverar den eller ett aktuellt svar ger positivt stöd. En risk eller ett sammanhang gör den aldrig relevant.
3. **Grundpoäng:**
   - aktiverande grundlänk: vikt 2 (matrisen i §14) eller 1 (bara §12);
   - stödjande grundlänk: 1.
4. **Fördjupning:**

   | Länk | Ja | Ibland | Nej |
   |---|---|---|---|
   | Primär | +8 | +4 | −4 |
   | Sekundär | +3 | +1 | – |

   - En variantlänk med Nej tar bort just den varianten.
   - En `neg`-länk (Q_A14) ger −3 vid Ja.
   - Oklart gör ingenting.
5. **Förutsättning:** Ja bekräftar den. Ibland gör lösningen situationsberoende, om den inte är bekräftad på annat håll.
6. **Hinder** (`limits`): sätter `obstacle`. Om samma lösning samtidigt har en bekräftelse markeras `contradiction` med båda frågorna. Hindret ligger kvar.
7. **Risk:** `manageable` ger −2 och visas med sin hantering. `situational` gör lösningen situationsberoende. `critical` spärrar Rekommenderad.
8. **Kontextuell relevans** (`fits`) bestäms av den sämsta som gäller: motsägs < svag < neutral < avsedd. Ett aktuellt primärt Ja lyfter klassen ett steg.
9. **Krav** (`recommend_requires`): de frågor som måste vara Ja och aktuella, till exempel FÄLLA MITTEN och STYR IN som kräver Q_B37.
10. **Nivå:**
    - **Rekommenderad:**
      - om lösningen har krav: ett aktuellt primärt Ja och alla krav uppfyllda;
      - annars: ett aktuellt Ja på en primär länk med funktionen *möjlighet* eller *variant*;
      - och i båda fallen: inget hinder, ingen kritisk risk, ingen motsagd matchbild, inte situationsberoende.
    - **Stöds:** ett primärt Ja eller Ibland, ett sekundärt Ja eller en bekräftad förutsättning.
    - **Grundförslag:** allt annat. Grundobservationer räcker aldrig till Stöds, hur många de än är.
11. **Erfarenhet:** ±2 poäng, bara inom samma nivå och klass.
12. **Ordning:**
    1. Hinder sist.
    2. Motsagd matchbild.
    3. Nivå.
    4. Primärt stöd.
    5. Kontextuell klass.
    6. Poäng.
    7. Prioritet.
    8. Id.
13. **Kort:** de tre första som varken har ett hinder eller en motsagd matchbild. Två varianter av samma lösning visas bara om båda har ett eget Ja.
14. **Att kontrollera** (`check`): visas när förutsättningen inte är bekräftad och lösningen är minst Stöds.

`levelReason` säger alltid varför en lösning har sin nivå, och
`ground`, `support`, `against`, `fitAgainst`, `risks`, `obstacles`,
`contradiction`, `missing`, `stale`, `intent` och `experience` förklarar resten
(T2.1 §25).

### 10.2 Frågor

Per spår, för obesvarade frågor som en regel lyfter fram eller som kan ge
en lösning:

| Del | Värde |
|---|---|
| Matchbild | regelns prioritet: 10, varierad typ 15, varierad spelyta och långt uppspel 20; nedprioritering −10 |
| Kan ge lösning | +4 för en primär länk till en relevant lösning, +2 om lösningen är ett kort, +1 för en sekundär länk |
| Kompletterar | +3 när lösningen redan har ett aktuellt Ja från en fråga med *annan* funktion |
| Kontroll | +6 per lösning med minst Stöds bland korten som frågan kan bekräfta, varna för eller visa ett hinder för |
| Ändrar inget beslut | −6 för en fråga som bara kan stödja en redan rekommenderad lösning (en annan variant räknas fortfarande) |
| Överlappar | −12 när en fråga med samma `topic` har ett aktuellt Ja eller Nej |
| Lösning sänkt | −3 när ett primärt Nej har sänkt lösningen |
| Spridning | −8 per redan vald fråga om samma lösning, variant *och* funktion |

Högst 4 frågor per spår, och en fixerad fråga ligger kvar. Varje förslag
bär `reasons` och `affects`, alltså vilka lösningar svaret kan påverka och frågans
funktion för var och en.

### 10.3 Ordningsoberoende

Allt beräknas från de aktuella svaren som mängd, och listorna går i paketets
ordning. Samma svar ger därför samma lösningsordning oavsett i vilken
ordning de registrerades (test 13). Det som kan skilja sig medan svaren
registreras är bara frågeurvalet, eftersom en fixerad fråga ligger kvar.

## 11. Före och efter (T2 → T2.1)

| Fall | T2 (bfa0849) | T2.1 |
|---|---|---|
| Scenario 6: 4+1 + Lång + Centralt | STÄNG MITTEN, LÅS KANT, FÄLLA MITTEN; långt uppspel borta ur korten | FÖRSTABOLL, ANDRABOLL, SÄKRA DJUP (avsedda för matchbilden). Kortuppspelslösningarna är *svaga i matchbilden* och hamnar efter |
| Scenario 6 efter Q_B14 och Q_B16 Ja | FÖRSTABOLL och ANDRABOLL Stöds (villkorade), STÄNG MITTEN tredje | FÖRSTABOLL och ANDRABOLL Rekommenderade, SÄKRA DJUP tredje. Q_B18 är markerad "ändrar inget beslut" |
| Q_A13 Ja (blandad press) | Q_A01 försvann (redundans −12) | Q_A01, Q_A14 och Q_A16 ligger kvar, Q_A01 och Q_A14 som "kompletterar". ROTERA: Stöds med "beteendet sett, möjligheten inte ännu"; Q_A01 Ja gör den Rekommenderad, Q_A14 Ja sänker den |
| BAKOM WINGBACK: 3-4-3, man, hög + Q_A19 Ja | Stöds, villkorad | **Rekommenderad** ("ett Ja visar möjligheten"); förutsättning, risk och "Kontrollera att vi når ytan innan den täcks" visas |
| FÄLLA MITTEN: kort, centralt + Q_B09 Ja | Stöds, villkorad | Stöds, "saknar Ja på Q_B37", med avsikt *utnyttja*; Q_B37 föreslås först (kontroll) |
| … + Q_B37 Ja | (fanns inte) | Rekommenderad ("kraven uppfyllda") |
| … + Q_B37 Nej | (fanns inte) | Hinder för FÄLLA MITTEN och STYR IN, som lämnar korten |
| … + Q_B29 Ja och Q_B37 Ja | Q_B29 gav hinder | Hinder plus **motsägelse** Q_B29 / Q_B37. Inget av svaren upphäver det andra |
| ÖVERBELASTA CENTRALT | Kunde inte nås (ingen fråga) | Q_A31 Ja ger Rekommenderad med den nya generella instruktionen och Eksjös centrala instruktion. Nej tar bort varianten, inte ÖVERBELASTA. Ibland ger situationsberoende |
| LÅS KANT + Q_B27 Ja | Stöds, villkorad, risk: spärrade Rekommenderad | Rekommenderad med *hanterbar risk* "Snabb spelvändning – bortre ytterbacken säkrar bortre sidan" (−2 poäng) |
| Nivåer i genomgångens tabeller | 83 Grundförslag, 173 Stöds, 5 Rekommenderad; "villkorad" 92 gånger | 318 Grundförslag, 75 Stöds, 84 Rekommenderad; ingen generell etikett. Genomgången innehåller fler steg än i T2, så antalen kan inte jämföras rakt av. Andelen visar ändå skiftet: Stöds kräver nu en fördjupad observation, och Rekommenderad kräver ett Ja som visar möjligheten |

## 12. Ändringslogg

### 12.1 Ändringar

**Paket**
- teamzone.core 1.0.0 → **1.1.0**.
- eksjo.a.core 1.0.0 → **1.1.0**.
- 1.0.0 har aldrig låsts eller byggts in i någon app.
- Kontrollsumman 1a78fde6ab32 är låst i ett test.

**Nya frågor**
- **Q_A31**:
  - lyfts fram av zon, blandad, 4-2-3-1, 4-1-4-1 och Q_A01 Nej;
  - variantlänk till ÖVERBELASTA CENTRALT.
- **Q_B37**:
  - lyfts fram av centralt uppspel och Q_B09 Ja eller Ibland, nedprioriteras vid långt uppspel;
  - bekräftar FÄLLA MITTEN och STYR IN, och ger hinder vid Nej.

**Ändrade kopplingar**

| Fråga | T2 | T2.1 |
|---|---|---|
| Q_A05 | primärt stöd för HITTA FRIA | sekundärt stöd + sammanhang |
| Q_A09 | bekräftade förutsättningen för VÄND | bekräftar inte längre |
| Q_A13 | möjlighetsidentifierande | *identifierande* för ROTERA |
| Q_A14 | primärt stöd för ROTERA | sammanhang + sänker ROTERA vid Ja (−3) |
| Q_A23 | bekräftade förutsättningen | bekräftar inte; variantlänken räcker för Rekommenderad |
| Q_A24 | bekräftade förutsättningen för BAKOM BACKLINJEN | bekräftar inte (ytan är sedd, inte nåbar) |
| Q_A27 | sekundärt stöd för RUNT | *primärt* stöd för RUNT; ÖVERBELASTA KANTEN är kvar som sekundär variant (hypotes) |
| Q_A29 | bekräftade förutsättningen för VÄND | bekräftar inte |
| Q_B07 | – | avsikt *bibehålla* för STÄNG MITTEN; bekräftar ANPASSA PRESS förutsättning (central kontroll, §15) |
| Q_B09 | bekräftade STYR IN | *identifierande* för FÄLLA MITTEN (avsikt *utnyttja*), sekundärt stöd för STYR IN och STÄNG MITTEN (avsikt *bibehålla*) |
| Q_B12 | variant EN PRESSARE TILL | *fördjupande* stöd för ANPASSA PRESS utan variant |
| Q_B15 | risk | **kritisk** risk för TVINGA LÅNGT |
| Q_B17 | primärt stöd för FÖRSTABOLL | sekundärt stöd för FÖRSTABOLL och SÄKRA DJUP |
| Q_B22 | risk | hanterbar risk med hantering |
| Q_B27, Q_B36 | risk | hanterbar risk med hantering |
| Q_B35 | – | bara sammanhang |

**Nya fält i paketet**
- På länkar: `function`, `severity` och `intent`.
- På frågor: `topic`, med fyra par:
  - Q_A07/Q_A28;
  - Q_A08/Q_A18;
  - Q_A09/Q_A29;
  - Q_B15/Q_B22.
- På lösningar:
  - `fits` för alla 24;
  - `recommend_requires` för FÄLLA MITTEN och STYR IN;
  - `check` för BAKOM, STYR IN, LÅS KANT, FÄLLA MITTEN och TVINGA LÅNGT;
  - `variants[].recommend_requires`, som stöds men ännu inte används.
- På paketet: `settings.draft_languages: ["en"]`.

**Regler**
- Varierad spelyta väger 20.
- Varierat uppspel väger 15.

**Generell text**
- ÖVERBELASTA CENTRALT har texten från §12.

**Eksjö**
- ÖVERBELASTA: grundtexten är neutral, och de fyra varianterna har egna texter.
- ANPASSA PRESS: fem varianter har texterna från §16.

**Motor**
- Avsnitt 10:
  - kontextuell relevans;
  - nivåer och `levelReason`;
  - riskernas allvarlighetsgrad;
  - motsägelse;
  - krav;
  - inaktuella svar räknas inte;
  - nya frågevärden: kompletterar, kontroll per lösning, ändrar inget beslut, överlappar och spridning per funktion.
- Avlägsnat:
  - flaggan `conditional`;
  - redundansavdraget efter ett primärt Ja;
  - halva poängen för svar som ska kontrolleras igen.

**Validering**
- Länkarnas `function`, `severity` (bara på risk) och `intent`.
- Frågornas `topic` (kort id).
- Att `fits` läses från en grundobservation med det svaret.
- Att `recommend_requires` pekar på en fråga som är länkad till lösningen (per lösning och per variant).
- `check`.
- Att `draft_languages` bara innehåller `en`.

**Versionslås** (§20)
- Innehållsnyckeln är `key@version#kontrollsumma` för taktisk kärna. Kontrollsumman är SHA-256 av innehållet med sorterade nycklar, så två appbyggen med olika innehåll delar aldrig ett lås. Äldre paket behåller `key@version`.
- Kön tar aldrig bort en registrering som får `content_version_conflict`. Den parkeras på enheten:
  - den visas;
  - den överlever omstart;
  - den hindrar inte andra registreringar;
  - senare ändringar av samma post väntar.
- `resendParked(lockedKey, compatible:)` skriver om innehållsnyckeln och skickar igen med samma id, så att inget dubbleras. Det som inte går att föra över ligger kvar, och konflikten visas.
- Meddelandet säger nu att registreringarna ligger kvar.

**Databas**
- Inga ändringar.

### 12.2 Egna taktiska tolkningar

Det här följer inte uttryckligen av specifikationen:

1. **Kontextuell relevans för alla 24 lösningar** (`FITS` i `core_content.mjs`):
   - Långt uppspel gör alla kortuppspelslösningar svaga (STÄNG MITTEN, STYR UT, STYR IN, LÅS KANT, FÄLLA MITTEN, TVINGA LÅNGT, KLIV, LÅS SPELARE, ANPASSA PRESS).
   - Kort uppspel gör FÖRSTABOLL och ANDRABOLL svaga.
   - Låg press *motsäger* ANVÄND MV och gör LOCKA, ÖVER och BAKOM svaga.
   - Hög press gör DRIV svag.
   - Zonpress gör ROTERA svag.
2. **Q_A27 Ja ger RUNT primärt stöd.** "VÄND och RUNT kan prioriteras före ÖVERBELASTA KANTEN" krävde att RUNT får ett eget stöd.
3. **Q_B09 → STÄNG MITTEN (sekundär, bibehålla).** Felvända centrala mottagare tolkas som att vår centrala kontroll fungerar. Det gör "Behåll central kontroll" (scenario 4) till ett kort.
4. **Q_B07 bekräftar ANPASSA PRESS förutsättning** (central kontroll).
5. **Q_A14 sänker ROTERA med 3 vid Ja.** Frågan räknas som fördjupande och primär, eftersom svaret kan ändra beslutet.
6. **Q_B15 är en *kritisk* risk för TVINGA LÅNGT,** medan övriga risker är hanterbara.
7. **Funktionen *identifierande*** används bara för Q_A13 → ROTERA och Q_B09 → FÄLLA MITTEN. Övriga primära stödlänkar räknas som möjlighetsidentifierande.
8. **De fyra överlappande paren.**
9. **Eksjös texter** för ÖVERBELASTA KANTEN, MELLANYTAN och EN SIDA.
10. **Att kontrollera-texterna** för BAKOM, LÅS KANT och TVINGA LÅNGT.

### 12.3 Ändrade testförväntningar från T2

| Test | Förut | Nu, och varför |
|---|---|---|
| Paketet | 66 fördjupningsfrågor | 68 (§21) |
| Varianterna | ÖVERBELASTA CENTRALT nåddes inte | nås bara via Q_A31 |
| Scenario 3 | VÄND, ÖVERBELASTA KANTEN, BAKOM WINGBACK | VÄND, RUNT, BAKOM WINGBACK, med ÖVERBELASTA KANTEN fyra (test 8) |
| Scenario 4 | FÄLLA MITTEN "villkorad" | `check` visas, eftersom Q_B37 saknas |
| Scenario 5 | LÅS KANT med risk inte Rekommenderad | Rekommenderad med hanterbar risk (§8) |
| Scenario 6 | SÄKRA DJUP inte bland korten | tredje kortet (§5.2) |
| Inre korridor | förutsättning bekräftad | inte bekräftad (§10.1); `check` visas |
| "Ett Ja gör samma fråga överflödig" | Q_A01 borta efter Q_A13 Ja | ersatt av "Ett Ja trycker inte undan en fråga med annan funktion" (§9.1) |

## 13. Testresultat

- **Nya T2.1-tester:** `test/live_analysis_core_t21_test.dart`, 33 tester:
  - test 1–14 och 16–18;
  - nio matchbilder som inte användes vid inställningen;
  - förklarbarhet;
  - att engelskan är ett utkast;
  - att en släppt version inte ändras;
  - fem valideringstester.

  Alla går igenom.
- **Test 15:** `test/live_analysis_version_conflict_test.dart`, 3 tester som alla går igenom:
  - parkering, omstart, återsändning utan dubblett;
  - det som inte går att föra över ligger kvar;
  - kontrollsumman är oberoende av nyckelordningen.
- **T2-testerna:** `test/live_analysis_core_test.dart`, 30 tester. De går igenom med förväntningarna i 12.3.
- **Hela liveanalys- och matchsviten:** se rapporten.

Ett test som går igenom visar inte att det taktiska resultatet är bra.
Bedömningen görs i genomgången.

## 14. Kvarstående och blockerande inför verklig match

1. **Blockerande (T3/T5): appen måste anropa `resendParked`.** Det ska ske när matchens låsta innehåll har lästs in (`get_analysis_content` → `locked`). Funktionen och kön finns och är testade, men anropet hör till vyn som byggs i T3.
2. **Blockerande: det globala baspaketet.** teamzone.core finns i dag bara i appen. Kontrollsumman gör att två olika byggen *upptäcks* som olika, men en enhet med fel bygge kan inte hämta det låsta innehållet. Förslag:
   - publicera teamzone.core som ett globalt serverpaket, så att låset pekar på paketrader (`package_ids`);
   - låt appen läsa det låsta innehållet därifrån.

   Det kräver ingen destruktiv migrering, bara en import. Det görs efter godkännande.
3. **Engelska:** alla texter är fortfarande kopior av svenskan och märkta som utkast. De ska översättas före en engelsk lansering.
4. **Grundförslagens inbördes ordning** avgörs av poäng när bara grundobservationer finns. Två exempel:
   - **3-4-3, man, hög:** RUNT, BAKOM och ANVÄND MV står före ROTERA. Alla fyra är avsedda för matchbilden. Efter första svaret i fördjupningen tar nivåerna över.
   - **Scenario 1 enligt specifikationen:** grundförslagen ska vara ROTERA, ANVÄND MV och BAKOM.

   Ska grundförslagen ha en egen prioritet per matchbild?
