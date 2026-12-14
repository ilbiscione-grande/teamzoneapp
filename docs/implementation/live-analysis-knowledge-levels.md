# Liveanalys – kunskapsstyrd i stället för tidsstyrd

Förslag 2026-12-14. Inget är byggt. Bygger vidare på Matchläge
([live-analysis-match-mode.md](live-analysis-match-mode.md)) och de responsiva
layouterna ([live-analysis-responsive.md](live-analysis-responsive.md)).

> Analysen utvecklas i takt med vår förståelse av matchen, inte i takt med
> matchklockan.

## 1. Granskning: var klockan styr i dag

Matchläge visar redan inga block, men motorn och Fördjupat styrs fortfarande av
minuten.

| Var | Vad tiden gör i dag | Effekt |
|---|---|---|
| `blockAt` + `workspace_controller.block` | Minuten väljer block: 0–5 Grundbilden, 6–15 Beteenden, från 16 Fördjupning. Tränaren kan välja annat block i Fördjupat, valet släpps när minuten når nästa block. | Det aktuella blocket är tidens, inte kunskapens. |
| `engine.dart` `blockAheadPenalty` (20) | −20 per block en fråga ligger före det aktuella. | En beteendefråga får vänta till minut 6 även om grundbilden var klar efter tre minuter. |
| `engine.dart` `blockBehindPenalty` (10) | −10 per block en fråga ligger efter. | Grundfrågor sjunker efter minut 6 även om de aldrig besvarats. |
| `engine.dart` `latePenalty` (15) | Efter minut 25 eller i andra halvlek: −15 på allt som inte kallats fram. | Minut 25 blir en mjuk gräns för hela analysen. |
| `workspace_situation.dart` `stageText` | Fördjupat visar "Grundbilden 0–5 min" vid frågan. | Tiden syns som ett krav. |
| `workspace_top.dart` `_BlockMenu` | Fördjupat har en blockmeny med räknare ("Fördjupning 8/8"). | En progressindikator. |
| `workspace_decisions.dart` | Beslutets kontext sparar blocket. | Bara historik. |
| Paketet | `blocks` kräver `from_minute`/`to_minute`. Villkoret `context.blocks` finns men används inte i exempelpaketet. | Formatet bär tiden. |

Det som **inte** är tidsstyrt och får stå kvar:

- Reglernas beroenden (en fråga kommer när det den bygger på är besvarat).
- `confirmAfterMinutes` (5): ett beteende ska ses igen vid ett annat tillfälle
  innan det räknas som bekräftat. Minuten är här kompletterande kontext, inte
  ett villkor för att gå vidare.
- Halvtidsfrågan ("Efter halvtid: samma som förut?") styrs av perioden.
- Paketets villkor `from_minute`/`to_minute`/`periods`/`scores` för enskilda
  regler, till exempel "sista tio minuterna". Det är innehållets val.

## 2. Tre analysnivåer

Paketets tre block blir tre **nivåer**, utan minuter:

1. **Grundstruktur** (i dag b1, 8 frågor): formation, formation med och utan
   boll, presshöjd, presskaraktär, speluppbyggnad, agerande vid bollvinst och
   bollförlust.
2. **Beteenden och mönster** (b2, 53 frågor).
3. **Taktiska samband och möjligheter** (b3, 19 frågor).

Åtgärder (Använd) och utvärderingar går att göra hela matchen, som i dag.

## 3. Kunskapsläge per område och spår

Motorn räknar för varje **område** (organisation, speluppbyggnad, press,
försvar, bollvinst, bollförlust, kanter och djup, fasta situationer) hur långt
vi vet:

- En nivå är **känd** i ett område när minst ett giltigt svar finns på den
  nivån (inte Oklart, inte inaktuellt).
- Ett område som saknar frågor på en lägre nivå lånar spårets: försvar (bara
  nivå 2) räknas som grundkänt när något område i samma spår har grundstruktur.

Eftersom kunskapen räknas per område är spåren oberoende: **De har bollen** kan
vara på nivå 3 i speluppbyggnad medan **Vi har bollen** fortfarande kartlägger
presshöjden.

### Poäng i stället för blockavdrag

| I dag | Förslag |
|---|---|
| −20 per block före det aktuella (minuten) | −20 per nivå under frågans som **inte är känd i området**. Grundstrukturen klar efter tre minuter → beteendefrågorna kommer direkt. Tar det femton minuter kommer de efter femton. |
| −10 per block efter det aktuella | Bort. En obesvarad grundfråga står kvar med full vikt tills området är känt. |
| −15 efter minut 25 eller i andra halvlek | **Mättnad:** −15 på en fråga som inte kallats fram när området redan är känt på frågans nivå. Vi frågar inte mer av samma sort bara för att det finns frågor. Ingen minut. |

Inget av detta är en spärr. En fråga som kallas fram (Problem/Möjlighet,
en lösning som väntar på den, Fråga igen, ändrat underlag, halvtid) får inget
avdrag, precis som i dag. Det som är under paketets tröskel
(`min_question_score` 40) föreslås inte, och då kan appen vara tyst.

### Prioritering, i ordning

Allt finns redan i motorn utom nivåavdraget och mättnaden:

1. Taktisk relevans: regelns styrka.
2. Tidigare observationer: följdfrågan till det som just besvarades (+15).
3. Informationsbehov: nivåavdrag och mättnad (nytt).
4. Problem och Möjlighet: +10, och frågorna kommer oavsett nivå.
5. Kritiska förutsättningar: en fråga som en lösning väntar på (+20).
6. Förändringar: Fråga igen, ändrat underlag, halvtid.

## 4. Dynamisk återgång

I dag: ett ändrat svar gör det som byggde på det inaktuellt
("Kontrollera: det den bygger på har ändrats"), **De har ändrat sig** öppnar
ett område på nytt för alla ledare, och efter halvtid kommer grundfrågorna
igen.

Nytt: **när ett grundsvar ändras** (formation, presshöjd, speluppbyggnad och
så vidare) sjunker områdets kunskap till nivå 1. Områdets svar på nivå 2 och 3
blir "ompröva" och kan komma tillbaka som Kontrollera-frågor. De sparas i
historiken och räknas inte som kunskap förrän de bekräftats igen.

Motståndarens spelarbyten registreras inte i rapporteringen i dag (bara våra
egna). De täcks av **De har ändrat sig** tills vidare.

## 5. Användarupplevelse

### Matchläge

Ingen tid och ingen räknare syns. Varje spår får en rad ovanför frågan med
**område och vad vi redan vet**, och en rad under med **varför frågan är
relevant**:

```
DE HAR BOLLEN                                    Byt
Speluppbyggnad · Vi vet: kort uppspel
Vem söker ytterbacken när han får bollen?
Eftersom de bygger kort via ytterbacken
[ Central MF ] [ Yttermittfältare ] [ Långt ] [ Oklart ]
```

- "Vi vet" visas bara när det finns något, med högst två svar i kortform.
- Varför-raden är regelns förklaring. En grundfråga utan regel har ingen.
- Raden "Det de brukar göra" står kvar för beteendefrågor.
- Finns ingen fråga, rekommendation eller utvärdering är spåret tyst ("Inget
  att fråga just nu.") och mittrutan tom.

### Fördjupat

- Blockmenyn med räknare tas bort.
- "Grundbilden 0–5 min" vid frågan blir område och nivå, till exempel
  "Press · Beteenden och mönster".

## 6. Paketformatet

- `blocks` betyder nivåer i den ordning de står. `from_minute`/`to_minute`
  blir valfria och används inte.
- `suggestions_per_block` accepteras fortfarande men används inte (redan
  sedan Matchläge).
- `context.blocks` i ett regelvillkor (oanvänt) varnas av valideringen och
  räknas som uppfyllt, så att äldre paket inte går sönder.
- Exempelpaketet blir 0.7.0: nivåernas namn byts och minuterna tas bort.
  Inga frågor eller lösningar läggs till.
- Beslutets kontext sparar områdets kunskapsnivå i stället för blocket. Äldre
  beslut behåller sitt block.
- Ingen databasmigrering.

## 7. Samordning med tidigare uppdrag

- **Responsivitet:** inga nya ytor. Raderna i spåret följer samma regler (ingen
  klippt text, 48 px knappar).
- **Problem och Möjlighet:** oförändrat, och markeringen tar fram frågor på alla
  nivåer.
- **Svepbara observationsfrågor och begriplighet:** de uppdragen finns inte i
  den här sessionen eller i repot. Förslaget behåller ett spår per sida med
  en fråga i taget och knappen Byt. Ett svep kan senare ersätta Byt och bläddra
  bland spårets frågor utan att motorn ändras.

## 8. Steg

| Steg | Innehåll |
|---|---|
| K1 | Motorn: nivåer, kunskapsläge per område, nivåavdrag och mättnad. Ta bort `blockAt`, blockvalet och minut-25-avdraget. |
| K2 | Återgång: ändrat grundsvar sänker områdets nivå och gör högre svar till "ompröva". |
| K3 | Skärmen: Matchlägets rader för område, vi vet och varför. Fördjupat utan blockmeny, med område och nivå vid frågan. |
| K4 | Paket 0.7.0, validering, tester och simulering med snabb tränare (grund klar efter tre minuter), långsam tränare (femton minuter), spår i olika takt, ändrad formation och halvtid. |

## 9. Beslut att ta

1. **När en nivå är känd:** minst ett giltigt svar på nivån i området
   (föreslås), eller alla nivåns frågor i området?
2. **Avdragen:** −20 per okänd nivå och −15 för mättnad, i stället för block-
   och minutavdragen?
3. **Ändrat grundsvar:** sänks områdets nivå och blir högre svar "ompröva"?
4. **Matchläge:** en rad för område och vad vi vet, och en rad för varför?
5. **Fördjupat:** blockmenyn bort?
6. **Motståndarens byten:** bara via De har ändrat sig tills vidare?
