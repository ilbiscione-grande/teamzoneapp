# Taktisk kärna 1.0 – genomgång svar för svar

Skapad av `flutter test test/live_analysis_core_probe_test.dart` från paketet teamzone.core 1.0.0 med Eksjös lagpaket. Varje rad är läget efter svaret på raden: högst fyra föreslagna frågor och högst tre lösningskort för spåret.

## Scenarierna i §30, svar för svar

### Scenario 1 – hög man-man-press i 3-4-3

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 3-4-3 | Q_A02, Q_A18, Q_A19, Q_A20 | RUNT (Grundförslag, villkorad) · BAKOM (Grundförslag, villkorad) |
| Q_A_TYPE = Man | Q_A02, Q_A01, Q_A16, Q_A03 | BAKOM (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) · HITTA FRIA (Grundförslag, villkorad) |
| Q_A_HEIGHT = Hög | Q_A02, Q_A04, Q_A16, Q_A25 | RUNT (Stöds, villkorad) · BAKOM (Stöds, villkorad) · HITTA FRIA (Stöds, villkorad) |
| Q_A01 = Ja | Q_A04, Q_A02, Q_A06, Q_A25 | ROTERA (Stöds, villkorad) · TREDJE MAN (Stöds, villkorad) · RUNT (Stöds, villkorad) |
| Q_A19 = Ja | Q_A02, Q_A04, Q_A06, Q_A16 | BAKOM WINGBACK (Stöds, villkorad) · ROTERA (Stöds, villkorad) · TREDJE MAN (Stöds, villkorad) |
| Q_A02 = Ja | Q_A04, Q_A16, Q_A03, Q_A06 | BAKOM MITTBACK (Stöds, villkorad) · BAKOM WINGBACK (Stöds, villkorad) · ROTERA (Stöds, villkorad) |
| Q_A04 = Ibland | Q_A16, Q_A03, Q_A06, Q_A17 | BAKOM MITTBACK (Stöds, villkorad) · BAKOM WINGBACK (Stöds, villkorad) · ROTERA (Stöds, villkorad) |

### Scenario 2 – mellanhög zonpress i 4-4-2

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 4-4-2 | Q_A17, Q_A18, Q_A10, Q_A25 | RUNT (Grundförslag, villkorad) · IGENOM (Grundförslag, villkorad) |
| Q_A_TYPE = Zon | Q_A18, Q_A17, Q_A10, Q_A12 | IGENOM (Stöds, villkorad) · RUNT (Grundförslag, villkorad) · ÖVERBELASTA (Grundförslag, villkorad) |
| Q_A_HEIGHT = Mellan | Q_A17, Q_A10, Q_A18, Q_A09 | IGENOM (Stöds, villkorad) · RUNT (Stöds, villkorad) · VÄND (Stöds, villkorad) |
| Q_A10 = Ja | Q_A17, Q_A18, Q_A26, Q_A09 | DRIV (Stöds, villkorad) · IGENOM (Stöds, villkorad) · LOCKA (Stöds, villkorad) |
| Q_A17 = Ja | Q_A18, Q_A26, Q_A09, Q_A12 | IGENOM (Stöds, villkorad) · DRIV (Stöds, villkorad) · LOCKA (Stöds, villkorad) |
| Q_A25 = Nej | Q_A18, Q_A26, Q_A09, Q_A12 | IGENOM (Stöds, villkorad) · DRIV (Stöds, villkorad) · LOCKA (Stöds, villkorad) |
| Q_A09 = Ja | Q_A18, Q_A12, Q_A26, Q_A06 | VÄND (Rekommenderad) · IGENOM (Stöds, villkorad) · DRIV (Stöds, villkorad) |

### Scenario 3 – lågt zonförsvar i 5-4-1

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 5-4-1 | Q_A27, Q_A28, Q_A19, Q_A29 | ÖVERBELASTA (Grundförslag, villkorad) · VÄND (Grundförslag, villkorad) |
| Q_A_TYPE = Zon | Q_A09, Q_A07, Q_A12, Q_A29 | ÖVERBELASTA (Stöds, villkorad) · VÄND (Stöds, villkorad) · IGENOM (Grundförslag, villkorad) |
| Q_A_HEIGHT = Låg | Q_A29, Q_A10, Q_A28, Q_A27 | ÖVERBELASTA (Stöds, villkorad) · VÄND (Stöds, villkorad) · DRIV (Grundförslag, villkorad) |
| Q_A27 = Ja | Q_A28, Q_A10, Q_A29, Q_A12 | VÄND (Stöds, villkorad) · ÖVERBELASTA KANTEN (Stöds, villkorad) · RUNT (Stöds, villkorad) |
| Q_A28 = Nej | Q_A10, Q_A29, Q_A12, Q_A18 | VÄND (Stöds, villkorad) · ÖVERBELASTA KANTEN (Stöds, villkorad) · RUNT (Stöds, villkorad) |
| Q_A19 = Ibland | Q_A10, Q_A29, Q_A12, Q_A18 | VÄND (Stöds, villkorad) · BAKOM WINGBACK (Stöds, situationsberoende, villkorad) · ÖVERBELASTA KANTEN (Stöds, villkorad) |
| Q_A29 = Ja | Q_A10, Q_A12, Q_A18, Q_A07 | VÄND (Rekommenderad) · BAKOM WINGBACK (Stöds, situationsberoende, villkorad) · ÖVERBELASTA KANTEN (Stöds, villkorad) |

### Scenario 4 – kort centralt uppspel i 3+2

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 3+2 | Q_B01, Q_B04, Q_B05, Q_B28 | STYR UT (Grundförslag, villkorad) · ANPASSA PRESS (Grundförslag, villkorad) |
| Q_B_TYPE = Kort | Q_B05, Q_B10, Q_B11, Q_B12 | ANPASSA PRESS (Stöds, villkorad) · STYR UT (Stöds, villkorad) · KLIV (Grundförslag, villkorad) |
| Q_B_AREA = Centralt | Q_B28, Q_B09, Q_B05, Q_B11 | ANPASSA PRESS (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B02 = Nej | Q_B28, Q_B09, Q_B05, Q_B11 | ANPASSA PRESS (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B09 = Ja | Q_B28, Q_B11, Q_B12, Q_B01 | FÄLLA MITTEN (Stöds, villkorad) · ANPASSA PRESS (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |
| Q_B04 = Ja | Q_B28, Q_B11, Q_B12, Q_B01 | LOCKA MITTBACK (Stöds, villkorad) · FÄLLA MITTEN (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |
| Q_B01 = Ibland | Q_B28, Q_B11, Q_B12, Q_B05 | LOCKA MITTBACK (Stöds, villkorad) · FÄLLA MITTEN (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |

### Scenario 5 – kort kantuppspel i 4+2

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 4+2 | Q_B24, Q_B08, Q_B01, Q_B05 | STÄNG MITTEN (Grundförslag, villkorad) · STYR UT (Grundförslag, villkorad) |
| Q_B_TYPE = Kort | Q_B24, Q_B10, Q_B09, Q_B08 | STÄNG MITTEN (Stöds, villkorad) · STYR UT (Stöds, villkorad) · KLIV (Grundförslag, villkorad) |
| Q_B_AREA = Kant | Q_B24, Q_B08, Q_B23, Q_B09 | STYR UT (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · LÅS KANT (Stöds, villkorad) |
| Q_B23 = Ja | Q_B24, Q_B09, Q_B27, Q_B08 | LÅS KANT (Stöds, villkorad) · STYR UT (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |
| Q_B24 = Ja | Q_B09, Q_B27, Q_B08, Q_B10 | STÄNG INSIDAN (Stöds, villkorad) · LÅS KANT (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B08 = Ja | Q_B09, Q_B27, Q_B10, Q_B11 | LÅS KANT (Stöds, villkorad) · STÄNG INSIDAN (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B26 = Ibland | Q_B10, Q_B09, Q_B27, Q_B11 | LÅS KANT (Stöds, villkorad) · STÄNG INSIDAN (Stöds, villkorad) · KLIV (Stöds, situationsberoende, villkorad) |

### Scenario 6 – långt centralt uppspel i 4+1

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 4+1 | Q_B02, Q_B08, Q_B13, Q_B23 | LÅS KANT (Grundförslag, villkorad) · LÅS SPELARE (Grundförslag, villkorad) |
| Q_B_TYPE = Lång | Q_B14, Q_B16, Q_B15, Q_B17 | LÅS KANT (Grundförslag, villkorad) · LÅS SPELARE (Grundförslag, villkorad) · FÖRSTABOLL (Grundförslag, villkorad) |
| Q_B_AREA = Centralt | Q_B14, Q_B16, Q_B15, Q_B17 | STÄNG MITTEN (Grundförslag, villkorad) · LÅS KANT (Grundförslag, villkorad) · FÄLLA MITTEN (Grundförslag, villkorad) |
| Q_B14 = Ja | Q_B16, Q_B15, Q_B29, Q_B02 | FÖRSTABOLL (Stöds, villkorad) · ANDRABOLL (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |
| Q_B16 = Ja | Q_B15, Q_B29, Q_B02, Q_B17 | FÖRSTABOLL (Stöds, villkorad) · ANDRABOLL (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |
| Q_B15 = Nej | Q_B29, Q_B02, Q_B17, Q_B08 | FÖRSTABOLL (Stöds, villkorad) · ANDRABOLL (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |
| Q_B18 = Ja | Q_B29, Q_B02, Q_B17, Q_B08 | FÖRSTABOLL (Stöds, villkorad) · ANDRABOLL (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |

## Matchbilder som inte användes för att ställa in vikterna

### 4-3-3, man, hög

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 4-3-3 | Q_A25, Q_A04, Q_A17, Q_A18 | HITTA FRIA (Grundförslag, villkorad) · RUNT (Grundförslag, villkorad) |
| Q_A_TYPE = Man | Q_A04, Q_A06, Q_A01, Q_A05 | HITTA FRIA (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) · TREDJE MAN (Grundförslag, villkorad) |
| Q_A_HEIGHT = Hög | Q_A04, Q_A25, Q_A17, Q_A16 | HITTA FRIA (Stöds, villkorad) · RUNT (Stöds, villkorad) · BAKOM (Stöds, villkorad) |
| Q_A06 = Ja | Q_A04, Q_A25, Q_A17, Q_A05 | TREDJE MAN (Rekommenderad) · HITTA FRIA (Stöds, villkorad) · RUNT (Stöds, villkorad) |
| Q_A05 = Nej | Q_A04, Q_A25, Q_A17, Q_A24 | TREDJE MAN (Rekommenderad) · HITTA FRIA (Stöds, villkorad) · RUNT (Stöds, villkorad) |

### 4-2-3-1, zon, mellan

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 4-2-3-1 | Q_A07, Q_A18, Q_A21, Q_A12 | IGENOM (Grundförslag, villkorad) · ÖVERBELASTA (Grundförslag, villkorad) |
| Q_A_TYPE = Zon | Q_A07, Q_A18, Q_A21, Q_A09 | IGENOM (Stöds, villkorad) · ÖVERBELASTA (Stöds, villkorad) · VÄND (Grundförslag, villkorad) |
| Q_A_HEIGHT = Mellan | Q_A17, Q_A10, Q_A18, Q_A09 | IGENOM (Stöds, villkorad) · ÖVERBELASTA (Stöds, villkorad) · VÄND (Stöds, villkorad) |
| Q_A07 = Ja | Q_A10, Q_A17, Q_A18, Q_A09 | IGENOM (Stöds, villkorad) · ÖVERBELASTA MELLANYTAN (Stöds, villkorad) · VÄND (Stöds, villkorad) |
| Q_A21 = Ja | Q_A10, Q_A17, Q_A18, Q_A09 | IGENOM (Stöds, villkorad) · ÖVERBELASTA MELLANYTAN (Stöds, villkorad) · VÄND (Stöds, villkorad) |
| Q_A11 = Nej | Q_A10, Q_A18, Q_A09, Q_A17 | IGENOM (Stöds, villkorad) · ÖVERBELASTA MELLANYTAN (Stöds, villkorad) · VÄND (Stöds, villkorad) |

### 3-5-2, blandad, låg

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_FORMATION = 3-5-2 | Q_A18, Q_A19, Q_A20, Q_A17 | RUNT (Grundförslag, villkorad) · BAKOM (Grundförslag, villkorad) |
| Q_A_TYPE = Blandad | Q_A01, Q_A06, Q_A16, Q_A03 | BAKOM (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) · TREDJE MAN (Grundförslag, villkorad) |
| Q_A_HEIGHT = Låg | Q_A01, Q_A16, Q_A03, Q_A19 | BAKOM (Stöds, villkorad) · ÖVERBELASTA (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) |
| Q_A19 = Nej | Q_A01, Q_A16, Q_A03, Q_A20 | BAKOM (Stöds, villkorad) · ÖVERBELASTA (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) |
| Q_A20 = Ja | Q_A01, Q_A16, Q_A03, Q_A27 | MELLAN MITTBACKAR (Stöds, villkorad) · ÖVERBELASTA (Stöds, villkorad) · ROTERA (Grundförslag, villkorad) |

### 2+2, varierad, varierat

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 2+2 | Q_B06, Q_B28, Q_B01, Q_B04 | STÄNG MITTEN (Grundförslag, villkorad) · STYR UT (Grundförslag, villkorad) |
| Q_B_TYPE = Varierad | Q_B06, Q_B19, Q_B28, Q_B22 | STYR UT (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) · TVINGA LÅNGT (Grundförslag, villkorad) |
| Q_B_AREA = Varierat | Q_B06, Q_B19, Q_B28, Q_B22 | STYR UT (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · TVINGA LÅNGT (Grundförslag, villkorad) |
| Q_B19 = Ja | Q_B06, Q_B28, Q_B22, Q_B21 | TVINGA LÅNGT (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B33 = Ja | Q_B28, Q_B22, Q_B20, Q_B21 | STYR UT (Stöds, villkorad) · TVINGA LÅNGT (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |

### 4+2, lång, kant

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 4+2 | Q_B24, Q_B08, Q_B01, Q_B05 | STÄNG MITTEN (Grundförslag, villkorad) · STYR UT (Grundförslag, villkorad) |
| Q_B_TYPE = Lång | Q_B14, Q_B16, Q_B15, Q_B17 | STÄNG MITTEN (Grundförslag, villkorad) · STYR UT (Grundförslag, villkorad) · FÖRSTABOLL (Grundförslag, villkorad) |
| Q_B_AREA = Kant | Q_B08, Q_B24, Q_B14, Q_B16 | STYR UT (Stöds, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) · LÅS KANT (Grundförslag, villkorad) |
| Q_B17 = Ja | Q_B15, Q_B08, Q_B16, Q_B24 | FÖRSTABOLL (Stöds, villkorad) · SÄKRA DJUP (Stöds, villkorad) · STYR UT (Stöds, villkorad) |
| Q_B15 = Ja | Q_B08, Q_B16, Q_B24, Q_B23 | SÄKRA DJUP (Stöds, villkorad) · FÖRSTABOLL (Stöds, villkorad) · STYR UT (Stöds, villkorad) |

### 3+3, kort, centralt – med rättvända mottagare

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_STRUCTURE = 3+3 | Q_B28, Q_B01, Q_B30, Q_B03 | STÄNG MITTEN (Grundförslag, villkorad) · ANPASSA PRESS (Grundförslag, villkorad) |
| Q_B_TYPE = Kort | Q_B10, Q_B11, Q_B12, Q_B28 | ANPASSA PRESS (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · KLIV (Grundförslag, villkorad) |
| Q_B_AREA = Centralt | Q_B09, Q_B28, Q_B30, Q_B11 | STÄNG MITTEN (Stöds, villkorad) · ANPASSA PRESS (Stöds, villkorad) · FÄLLA MITTEN (Stöds, villkorad) |
| Q_B09 = Ja | Q_B28, Q_B30, Q_B02, Q_B10 | FÄLLA MITTEN (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) · LÅS SPELARE (Stöds, villkorad) |
| Q_B29 = Ja | Q_B02, Q_B11, Q_B12, Q_B01 | STÄNG MITTEN (Stöds, villkorad) · LÅS SPELARE (Stöds, villkorad) · ANPASSA PRESS (Stöds, villkorad) |

## Varianter, nivåer och hinder

### BAKOM byter variant

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_TYPE = Man | Q_A06, Q_A01, Q_A05, Q_A16 | ROTERA (Grundförslag, villkorad) · HITTA FRIA (Grundförslag, villkorad) · TREDJE MAN (Grundförslag, villkorad) |
| Q_A_HEIGHT = Hög | Q_A04, Q_A16, Q_A02, Q_A03 | HITTA FRIA (Stöds, villkorad) · BAKOM (Stöds, villkorad) · ANVÄND MV (Grundförslag, villkorad) |
| Q_A19 = Nej | Q_A04, Q_A16, Q_A02, Q_A03 | HITTA FRIA (Stöds, villkorad) · BAKOM (Stöds, villkorad) · ANVÄND MV (Grundförslag, villkorad) |
| Q_A02 = Ja | Q_A04, Q_A16, Q_A03, Q_A05 | BAKOM MITTBACK (Stöds, villkorad) · HITTA FRIA (Stöds, villkorad) · ANVÄND MV (Grundförslag, villkorad) |
| Q_A23 = Ja | Q_A04, Q_A16, Q_A03, Q_A05 | INRE KORRIDOR (Rekommenderad) · BAKOM MITTBACK (Stöds, villkorad) · HITTA FRIA (Stöds, villkorad) |

### FÄLLA MITTEN blir villkorad och sedan ett hinder

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_TYPE = Kort | Q_B10, Q_B11, Q_B12, Q_B09 | KLIV (Grundförslag, villkorad) · ANPASSA PRESS (Grundförslag, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |
| Q_B_AREA = Centralt | Q_B09, Q_B29, Q_B10, Q_B02 | STÄNG MITTEN (Stöds, villkorad) · FÄLLA MITTEN (Stöds, villkorad) · KLIV (Grundförslag, villkorad) |
| Q_B09 = Ja | Q_B29, Q_B02, Q_B10, Q_B11 | FÄLLA MITTEN (Stöds, villkorad) · LÅS SPELARE (Stöds, villkorad) · STÄNG MITTEN (Stöds, villkorad) |
| Q_B29 = Ja | Q_B02, Q_B10, Q_B11, Q_B12 | STÄNG MITTEN (Stöds, villkorad) · LÅS SPELARE (Stöds, villkorad) · KLIV (Grundförslag, villkorad) |

### LÅS KANT med risk för spelvändning

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_B_TYPE = Kort | Q_B10, Q_B11, Q_B12, Q_B09 | KLIV (Grundförslag, villkorad) · ANPASSA PRESS (Grundförslag, villkorad) · STÄNG MITTEN (Grundförslag, villkorad) |
| Q_B_AREA = Kant | Q_B09, Q_B08, Q_B24, Q_B27 | STYR UT (Stöds, villkorad) · LÅS KANT (Stöds, villkorad) · STYR IN (Stöds, villkorad) |
| Q_B08 = Ja | Q_B09, Q_B24, Q_B27, Q_B10 | LÅS KANT (Stöds, villkorad) · STYR UT (Stöds, villkorad) · STYR IN (Stöds, villkorad) |
| Q_B27 = Ja | Q_B09, Q_B24, Q_B10, Q_B11 | LÅS KANT (Stöds, villkorad, risk) · STYR UT (Stöds, villkorad) · STYR IN (Stöds, villkorad) |

### Ibland ger situationsberoende

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_HEIGHT = Hög | Q_A04, Q_A17, Q_A25, Q_A24 | ANVÄND MV (Grundförslag, villkorad) · RUNT (Grundförslag, villkorad) · IGENOM (Grundförslag, villkorad) |
| Q_A_TYPE = Man | Q_A04, Q_A16, Q_A02, Q_A03 | HITTA FRIA (Stöds, villkorad) · BAKOM (Stöds, villkorad) · ANVÄND MV (Grundförslag, villkorad) |
| Q_A04 = Ibland | Q_A16, Q_A02, Q_A03, Q_A05 | ANVÄND MV (Stöds, situationsberoende, villkorad) · HITTA FRIA (Stöds, villkorad) · BAKOM (Stöds, villkorad) |

### Oklart ändrar ingenting

| Svar | Föreslagna frågor | Lösningskort |
|---|---|---|
| Q_A_TYPE = Zon | Q_A09, Q_A07, Q_A12, Q_A18 | IGENOM (Grundförslag, villkorad) · ÖVERBELASTA (Grundförslag, villkorad) · VÄND (Grundförslag, villkorad) |
| Q_A07 = Oklart | Q_A09, Q_A11, Q_A12, Q_A18 | IGENOM (Grundförslag, villkorad) · ÖVERBELASTA (Grundförslag, villkorad) · VÄND (Grundförslag, villkorad) |

## Om Nej: undersök i stället (§17)

- Q_A02 = Nej → Spel på mötande forward
- Q_A01 = Nej → Lokala numerära överlägen centralt
- Q_B16 = Nej → Möjlighet till snabb omställning efter bollvinst
- Q_B14 = Nej → Alternativa mottagare och nedfallsytor

