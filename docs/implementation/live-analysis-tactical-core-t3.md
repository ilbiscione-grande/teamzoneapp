# Liveanalys T3 – nytt Matchläge på den taktiska kärnan

Datum: 2026-12-16. Underlag: T3-specifikationen (T3.1–T3.5). Kärnan
teamzone.core / eksjo.a.core 1.2.0 är oförändrad (frysningen från T2.2 gäller).

## 1. Vad som byggts

| Del | Fil | Innehåll |
| --- | --- | --- |
| Tillstånd | `core_match_controller.dart` | Spår, öppna val, frågekort per spår (visad fråga, historik, hoppade), vald lösning per spår, utfälld instruktion. Allt registrerat går via den befintliga arbetsytan. |
| T3.1 layout | `core_match_view.dart` | Mobil (< 600): ett spår i taget med växel. Liggande mobil (höjd < 480): två kolumner. Surfplatta (600–1023): båda spåren sida vid sida. Dator (≥ 1024, med Rapportering från 1280): Rapportering + Vi har bollen + De har bollen + Tidigare beslut (kolumnen när analysytan ≥ 1100 px, annars en knapp med antal). |
| T3.2 grundbild | `core_ground_view.dart` | Grundformation för sig (blockerar inget). Tre celler per spår; den första obesvarade öppnas direkt, ett tryck registrerar och öppnar nästa. Valfri ordning, Hoppa (registrerar inget), stäng, ändra, Oklart. |
| T3.2 fördjupning | `core_question_view.dart` | Ett kort per spår, högst 4 frågor från motorn, fyra stora knappar. Svep, Hoppa, Tillbaka, prickar. "1/4 · 3 svar" öppnar svaren för ändring. Listikonen öppnar alla frågor (Fördjupat). Grundändring markerar berörda svar "att kontrollera" via `coreRecheck`. |
| T3.3 lösningar | `core_solution_view.dart` | Väljarrad (högst 3, grön prick = förstahandsval, varianter med eget namn). Ett kort: nivå, Situationsberoende, instruktion (lagets om den finns), Underlag ur verkliga observationer, Förutsättning, risker/hinder/motsägelse direkt, Aktivera, Mer info. Inga poäng eller procent. Tränarens val står kvar så länge lösningen erbjuds. |
| T3.4 instruktioner | `core_instruction_view.dart` | En vågrät rad (grön = vi, blå = de), symbol för senaste utvärdering, prick för "kan vara inaktuell". Ett kort utfällt åt gången med Aktiv sedan mm:ss, egen utvärderingsfråga, Ja/Delvis/Nej/Oklart, räkning ("2 Ja · 1 Delvis"), Avsluta instruktion. Utvärdering = två tryck, fälls ihop, kvittens med Ångra. Tidigare beslut med räkning eller "Inte utvärderad". |
| T3.5 / D4 | `workspace_view.dart` | Matchens innehåll läses efter metod och lås (`loadMatchContent`). Är det oläsbart visas en spärr, inget annat paket används. Parkerade registreringar skickas om under det låsta paketet med kontrollen `meansTheSameIn`. |

Aktivering: ett tryck, ingen dialog, dubbelaktivering av samma lösning och
variant hindras. Ögonblicksbilden (`detail.context`) innehåller grundformation,
grundsvar, relevanta fördjupade svar, innehållsversion (`detail.content`),
lösning, variant, lagets instruktion, minut, period och ställning.

## 2. Vad som återanvänts

- Registreringen: `AnalysisSync` (kö, offline, parkering, `resendParked`,
  `voidItem`), `LiveRecords`, `LiveWorkspaceController` (beslut, avslut,
  snabbutvärdering, erfarenheter).
- Kärnans motor oförändrad: `coreSolutions`, `coreQuestions`, `coreRecheck`,
  `coreLostRelevance`, `coreActivationContext`.
- Rapporteringen orörd. Den delade arbetsytan (Rapportering|Analys, panelen från
  1280) är densamma.
- Tre små tillägg i arbetsytan: `recordItem`/`now`/`refresh`, `evaluateQuick`
  returnerar utvärderingen, `undoEvaluation` och `ExperienceQueue.remove`.

## 3. Avvikelser och tolkningar

1. **Metodval:** nya matcher får kärnan. En match med någon registrering under ett
   gammalt innehåll (nyckel utan `#`) behåller den gamla vyn och sina versioner.
   Ett lås på servern går alltid före.
2. **Analysraden i Rapportering** (ReportStrip) visas bara för matcher med gammal
   metod, eftersom den läser den gamla motorn. Den behöver en kärnversion (förslag
   till T4).
3. **Fördjupat** är ett ark med alla frågor per spår, grupperade A–G.
4. **Oklart** som utvärdering sparas som `too_early`. Servern räknar det som
   otillräckligt underlag, aldrig som misslyckat. Ingen DB-ändring.
5. **Förväntad effekt** finns inte i kärnpaketet (inget `effect`-fält). Den visas
   och sparas därför inte.
6. **Erfarenhetsvikt:** motorn får en tom erfarenhetskarta. Erfarenheter visas som
   antal i Mer info. Att mata modellens erfarenhetsinflytande är ett eget steg.
7. **Grundändringar** sparas med `revision: change`, fördjupade med `correction`.
8. **Ångra:** tar bort exakt den registreringen (`voidItem`), också offline i kön.
   Begränsning: om en erfarenhetsrad redan sparats på servern för ett beslut vars
   enda utvärdering ångras, står raden kvar (det finns inget borttagnings-API).
   Förslag, inte gjort: `list_tactical_experiences` hoppar över rader vars
   utvärdering är makulerad. Det kräver ditt godkännande för en DB-ändring.

## 4. Testresultat (2026-12-16)

- `dart analyze lib test`: inga anmärkningar.
- `test/live_analysis_core_match_test.dart` (A–E, Gullringen, D, E): 12/12.
- `test/live_analysis_core_layout_test.dart` (F: 8 storlekar, större text,
  vridning/storleksbyte; D4: offline → parkerad → omskickad under låset, spärr
  för oläsbart innehåll, gammal match behåller gammal vy): 14/14.
- Live-analys- och matchsviterna: 488 godkända, 2 överhoppade (skärmbilder).
- Hela Flutter-sviten: 1536 godkända, 3 fel utanför analysen: två SQL-texttester i
  `auth04_membership_application_test.dart` (kända CRLF-fel) och
  `match_module_dates_test.dart` "Next match · Tomorrow" (läser dagens klocka).
- Servertester: `analysis_content_import`, `live_analysis_tactical_core` och
  `live_analysis_2` godkända.

## 5. Skärmbilder

I `docs/implementation/live-analysis-t3/` (t3-<bredd>x<höjd>.png, plus
`390x844-instruktion` och `390x844-de-har-bollen`). De tas med:

```
flutter test test/match_live_analysis_ui_test.dart --plain-name "core Matchläge (T3)" --dart-define=SCREENS=<mapp> --dart-define=ICON_FONT=<materialicons-regular.otf>
```

## 6. D4

Klar enligt ovan. Serverns importkontroll rättades i ed3aa9a (migration
20270612090000, endast funktion). Den körs bara på test-DB och finns inte i
produktion. Den behöver godkännas och köras på live när kärnan ska dit.

## 7. Blockerare och öppna frågor

- Ångra och erfarenhetsraden på servern (punkt 3.8): förslag väntar på
  godkännande.
- Analysraden i Rapportering för kärnmatcher (punkt 3.2).
- Paketet saknar förväntad effekt (punkt 3.5). Tas med i nästa innehållsversion
  om du vill.
- Produktion: live-DB saknar kärnans migreringar. Inget är gjort där.

## 8. Så testar du

1. Öppna en ny match på test.teamzoneapp.se (eller i testappen) och välj Analys.
2. Vi har bollen: tryck 3-4-3, Man, Hög. Tre tryck ger tre svar, och förslagen
   visas direkt.
3. Svara på frågekortet, svep, Hoppa och tillbaka. Lösningarna ändras efter
   varje svar.
4. Välj en annan lösning i raden, Mer info, Aktivera. Instruktionen hamnar i raden.
5. Tryck på instruktionen, Ja, sedan Ångra, sedan Delvis. Avsluta instruktion,
   och den syns i Tidigare beslut.
6. Ändra Presshöjd: instruktionen får en prick (kan vara inaktuell) men står kvar.
7. Vänd telefonen och ändra fönsterstorlek på datorn: inget försvinner.
