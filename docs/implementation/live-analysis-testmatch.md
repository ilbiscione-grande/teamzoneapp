# Liveanalys – testmanus för match med två enheter

Praktiskt test enligt planen (`live-analysis.md`, "Praktiskt test"): två
enheter, 20 minuters speltid, nätet av och på, och tid per registrering mot
målet **högst 2 sekunder**. Allt sker i testmiljön (test.teamzoneapp.se och
appen TeamZone Test) mot test-databasen. Inget påverkar live.

Täcker steg 1c–3a: Rapportering och Analys samtidigt, realtid, utkorgen
offline, mönster, förslag, justeringar, utvärdering och halvtid. Sedan
2026-12-05 även att appen startar offline och att Rapportering köar
händelser. Klockan (start, paus, halvtid, slutsignal) kräver fortfarande
nät.

---

## Förberedelser (10 min)

**Enheter**
- **A – telefonen** med TeamZone Test. Sköter Rapportering och analyserar.
- **B – dator eller surfplatta** med test.teamzoneapp.se i Chrome. Bara
  Analys. Ligg gärna liggande eller i ett brett fönster (minst 900 px), så
  att den breda layouten också testas.

**Konton**
- A loggas in som **huvudtränare** (har rätt att förbereda matcher).
- B loggas in som en ledare med **bara analysrätt**, om ett sådant konto
  finns. Annars samma eller ett annat huvudtränarkonto; hoppa då över stegen
  märkta *(rätt)*.

**Matchen**
- Skapa en match i dag för testlaget med **två halvlekar à 10 minuter**.
- Öppna matchen på båda enheterna: Match → matchen → Live → **Analys**.

**Att ha till hands**
- Ett tidtagarur (telefonens klocka på B räcker) för att mäta registreringar.
- Tabellen längst ner för att fylla i.
- Flygplansläge på A. I Chrome på B: F12 → fliken Network → välj
  **Offline** (och **No throttling** för att gå online igen).

---

## Första halvlek (minut 0–10)

| Min | Enhet | Gör | Förväntat |
|---|---|---|---|
| 0 | A | Rapportering → starta matchen. Byt till Analys. | Huvudet visar 0–0 · 1' · 1:a halvlek · **Synkat** på **båda** enheterna, samma minut. |
| 1 | B | Tryck **Manorienterad press** (Deras press). | Räknaren blir 1 på B och inom några sekunder på A. Mät tiden: från att du bestämt dig till att räknaren ändrats. |
| 2 | B | Tryck samma igen. Mät. | 2 på båda. Taktik får en prick. |
| 3 | B | Tryck samma en tredje gång. Mät. | Matchbild får en prick. Under Att verifiera: "Möjligt mönster – inte verifierat", "3 gånger". **Inga procent** någonstans. |
| 3 | A | Matchbild → **Bekräfta** mönstret. | Det flyttar till Bekräftade mönster på båda enheterna. |
| 4 | A | Rapportering → registrera ett mål för oss. | Huvudet på B visar 1–0. Händelsekartan på A uppdateras utan omladdning. |
| 4 | B | **Långt tryck** på en observation (t.ex. Hög backlinje) → fyll i tröjnummer och Hög prioritet → spara. | Registreras med detaljerna; syns i Logg på A med #nummer och Hög prioritet. |
| 5 | B | Taktik → förslaget **Rotera och tredjemansspel** → **Gör till justering** → spara. | *(rätt)* Sparas som **Föreslagen**, B ser "Väntar på beslut". Med huvudtränare på B: välj status själv. |
| 5 | A | Taktik → justeringen under Föreslagna → **Kommunicerad**. | Den flyttar till **Aktiva instruktioner** på båda, med "gäller sedan 5'". Förslaget försvinner från Förslag. |

### Offline (minut 6–9)

| Min | Enhet | Gör | Förväntat |
|---|---|---|---|
| 6 | B | Gå **offline** (Chrome: Network → Offline). | Chippen visar **Offline**. |
| 6–7 | B | Registrera 3 observationer, en strukturändring (Deras uppspel → 4-4-2) och utvärdera justeringen **För tidigt**. | Allt syns direkt på B. Chippen visar "Offline · 5 väntar" (ungefär). |
| 7 | A | Registrera 2 observationer i Analys (online). | Syns på A. Syns **inte** på B (B är offline). |
| 8 | A | Slå på **flygplansläge**. Rapportering → registrera ett skott. | Rutan "1 händelse väntar på nät …". Skottet syns i händelselistan. **Inget** felmeddelande. |
| 8 | A | Analys → registrera en observation (fortfarande offline). Svep bort appen helt och öppna den igen, fortfarande i flygplansläge. | Appen **startar** med remsan "Offline – visar det som senast hämtades" överst. Gå till Match → matchen → Live: matchen, klockan och skottet (väntande) finns kvar, och i Analys väntar observationen. **Ingenting försvunnet.** |
| 9 | A + B | Gå online igen på båda (flygplansläge av; Chrome: No throttling). Tryck inte på något. | Inom ungefär 15 sekunder: remsan och rutan "väntar på nät" försvinner, och **Synkat** visas på båda. Samma räknare på båda. I Logg: varje registrering **en gång**, inga dubbletter. Skottet finns en gång, även på B. |

### Halvtid (minut 10)

| Min | Enhet | Gör | Förväntat |
|---|---|---|---|
| 10 | A | Rapportering → avsluta första halvlek. | Analys visar på båda ett kort: "1:a halvlek är slut. Sammanställning och tre budskap." |
| 10 | A | **Öppna** → kontrollera antalet observationer i rubriken mot Logg. | Titeln **Halvtid**. Antalet stämmer med första halvlekens observationer. Struktur, återkommande beteenden, justeringen och utvärderingen syns. |
| 10 | A | Välj ett förslag under Utnyttja, skriv ett eget Fortsätt med → **Spara**. Stäng med krysset. | "Sparad 10' …". Kortet försvinner. |
| 10 | B | Taktik → **Sammanställning**. | Samma tre budskap. *(rätt)* Fälten går inte att ändra, ingen Spara-knapp. |

---

## Andra halvlek (minut 11–20)

| Min | Enhet | Gör | Förväntat |
|---|---|---|---|
| 11 | A | Starta andra halvlek. | 2:a halvlek i huvudet på båda. |
| 12 | A | Matchbild → **Avfärda** ett mönster som syns. | Det läggs under "Avfärdade och inaktuella". |
| 13 | B | Registrera samma observation en gång till. | Mönstret kommer tillbaka med "1 nya sedan bedömningen". |
| 14 | B | Taktik → ett annat förslag → **Inte nu**. | Läggs under "Inte nu (1)". |
| 15 | A | Aktiva instruktioner → utvärdera **Fungerar delvis** via ikonen (mer), skriv en anteckning. | Utvärderingen syns på kortet på båda. Raden **Före / Efter** visas med perioder och antal, och "osäkert" om tiden är kort. |
| 16 | A + B | Ändra **samma** observation i Logg på båda samtidigt (tryck på raden, ändra detalj, spara). | Den ena får "Någon annan ändrade samtidigt. Den senaste versionen visas nu." Ingen krasch, inga dubbletter. |
| 17 | A | Vänd telefonen till liggande och tillbaka. | Inget försvinner; man är kvar i samma flik. |
| 18 | B | Logg → ett observationsrad → **flaggan** → skriv en instruktion → spara. | En justering som bygger på den observationen. |
| 20 | A | Avsluta matchen. Öppna Sammanställning → välj **2:a halvlek** och **Hittills**. | Andra halvleken räknar bara sina observationer. Hittills räknar alla. |

---

## Mätningar att fylla i

**Tid per registrering** (mål högst 2 s, från beslut till att räknaren ändras)

| # | Enhet | Observation | Sekunder |
|---|---|---|---|
| 1 | B | | |
| 2 | B | | |
| 3 | B | | |
| 4 | A | | |
| 5 | A | | |
| 6 | B, långt tryck med detaljer | | |

**Realtid** (från registrering på ena enheten till att den syns på den andra)

| # | Från → till | Sekunder |
|---|---|---|
| 1 | B → A | |
| 2 | A → B | |

**Offline**
- Hur lång tid tills "Synkat" efter att nätet kom tillbaka: ____ s
- Dubbletter i Logg efter synk: ja / nej
- Försvann något när appen sveptes bort offline: ja / nej
- Startade appen i flygplansläge: ja / nej
- Kom skottet från Rapportering fram av sig självt: ja / nej

---

## Skicka tillbaka

För varje steg som **inte** blev som förväntat:
1. Minut och enhet.
2. Vad du såg (en skärmdump om det går).
3. Om det gick att fortsätta ändå.

Plus tabellerna ovan. Det räcker att skriva i chatten.
