# Innehållspaket för liveanalysen

Liveanalysens fotbollsinnehåll – frågor, svar, beroenden och taktiska
lösningar – levereras som **innehållspaket i JSON**, inte som kod
(Live Analysis 2.0, `docs/implementation/live-analysis-2.md` §7).

- **Schema:** [`live-analysis-content.schema.json`](live-analysis-content.schema.json)
  (JSON Schema 2020-12). Redigerare som VS Code ger autokomplettering och fel om filen börjar med
  `"$schema": "…/live-analysis-content.schema.json"`; nyckeln får stå kvar
  vid import.
- **Exempel:** [`assets/live_analysis/teamzone_example.json`](../../assets/live_analysis/teamzone_example.json)
  – byggt från specens exempel för att testa motorn. Inte slutgiltigt.
- **Kontroll:** appens validator
  (`lib/src/features/match_workspace/live_analysis/content_validate.dart`)
  kontrollerar formen och det ett schema inte kan: unika id:n, att alla
  referenser finns och att svar hör till sin fråga. Okända nycklar är fel.
  Felen anges med plats, t.ex. `rules[3].when.all[1].answer.in[0]`.

## Delarna

| Del | Vad | Viktigt |
|---|---|---|
| `package` | nyckel, version (1.2.0), nivå (`global`/`club`/`team`/`match`), titel | Ny version = nytt paket; en match låses till den version den startade med. |
| `blocks` | tidsblocken (b1 0–5, b2 6–15, b3 16–25) | Vägledande, inte låsta. |
| `areas` | analysområden; `flaggable` = kan markeras som Problem/Möjlighet; `situation` = spelets skede (`shape`, `their_ball`, `our_ball`, `they_win`, `they_lose`, `set_piece`), visas som rubrik över frågan | |
| `factors` | taktiska faktorer med vikt | Avgör vad som är "liknande situation" i erfarenhetsbanken. |
| `questions` | fråga, block, område, svarstyp, svar | `suggested: true` = föreslås utan regel (grundbilden). Alla andra nås via regler och alltid via Övrigt. |
| `rules` | `activate` (föreslå), `deprioritize` (sänk), `focus` (fokusområde i block 3) | `when` är ett villkor, `explain` är texten bakom "Varför". |
| `responses` | taktiska lösningar | Träffprocent: varje `requires` väger 2, varje `verify` 1 (`supports` påverkar bara ordningen); Ibland/Delvis/Varierar ger halva. Visas från `settings.solution_threshold` (standard 30 %), röd → grön ram efter procent. Ett `requires` som besvarats annorlunda eller `blocks` som gäller → föreslås inte. `hidden: true` (i klubbens eller lagets lager) = föreslås aldrig. Alla `requires` uppfyllda: förstahand / att undersöka (`verify` saknas) / situationsberoende (`situational_when`). |
| `principles` | spelprinciper | Lagets egna hör hemma i lagpaketet. |

**Svarstyper:** `single`, `multi`, `yes_no_sometimes`, `yes_partly_no`,
`number`, `formation`, `position`, `shirt_number`, `direction`, `zone`,
`frequency`, `outcome`. Ja/Ibland/Nej, Ja/Delvis/Nej och formationer har
standardsvar. **Oklart** läggs till automatiskt (stäng av med
`allow_unclear: false`), **Annat** med `allow_other: true`.

**Svarens betydelse** (`meaning`): `present` (förval), `absent`
(observerat och bedömt som frånvarande, t.ex. Inget/Nej), `unclear`,
`varies`, `other`. *Ej observerat* är att frågan saknar svar. `absent` och
`unclear` kan aldrig kombineras med andra svar i ett flerval; markera
fler med `exclusive: true`.

**Villkor** – ett objekt med exakt en nyckel, nästlat högst åtta nivåer:

```json
{"all": [
  {"answer": {"question": "q.build_up.type", "in": ["short"]}},
  {"any": [{"answer": {"question": "q.bu.route", "in": ["wide"]}},
           {"flag": {"type": "opportunity", "area": "wide_depth"}}]},
  {"not": {"unclear": "q.press.height"}}
]}
```

`answer`, `answered`, `unanswered`, `unclear`, `flag` (problem/
opportunity, område), `set_piece` (en registrerad fast situation: `type` hörna/frispark/inkast/straff, `side` us/them, `min` antal gånger, standard 1; tar som en markering fram sina frågor först), `context` (block, period, minuter, resultat),
`count` (antal besvarade i ett område), `decision` (lösning i viss status),
`all`, `any`, `not`.
