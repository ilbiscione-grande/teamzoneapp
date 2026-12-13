# Förslag: tydligare gränssnitt utifrån roller och paket

Status: UI-01–07 beslutade 2026-12-06 av produktägaren, inget byggt. Bygger på beslutspaket 14
(`docs/specification/source/29_packages_and_roles_decision.md`).

## 1. Nuläge – vad som gör appen rörig

Genomgång av navigeringen (`lib/src/app/navigation_panel.dart`,
`product_shell.dart`), Inställningar (`features/account/profile_settings_surface.dart`),
Klubb (`features/overview/club_admin_surface.dart`, `club_home_surface.dart`),
Laget (`features/roster/roster_surface.dart`) och Arbetsytor.

### 1.1 Samma sak nås från många ställen

| Funktion | Nås i dag från |
|---|---|
| Lagstatistik | Laget → Statistik, sidopanel (Arbetsytor), Mer, Arbetsytor-sidan |
| Publika sidor | sidopanel (Verktyg), Mer, Inställningar → Publika sidor, "Vår publika sida" i Mer |
| Klubbmärke, färger, verifiering | Inställningar → Klubb, Klubb → Klubben; verifiering även Laget → Översikt |
| Abonnemang | sidopanel (Administration), Mer, Klubb-sidan |
| Domartillsättning | sidopanel (Verktyg), Mer, Klubb-sidan, klubbens hemsida |
| Ekonomi, Styrelse | sidopanel (Administration), Mer, rutor på Klubb-sidan och klubbens hem |
| Min profil | profilhuvudet, profilknappen, Mer, Inställningar |
| Mina resor | sidopanel (Verktyg) och Inställningar → Personligt |
| Bjud in, Ledare och roller, Medlemsansökningar | Genvägar-arket (`?action=`), Laget, Klubb |

### 1.2 Grupperna följer inte rollerna

- **Verktyg** blandar personligt (Mina resor), lag (Turneringar) och klubb
  (Klubb, Nyhetsredaktion, Domare).
- **Administration** (Ekonomi, Styrelse, Kontrakt, Reseersättningar, Abonnemang)
  ligger bredvid **Klubb**, som själv också har Styrelse, Ledargrupper och Abonnemang.
- **Inställningar** innehåller saker som inte är inställningar: Mina avgifter,
  Mina kontrakt, Mina resor, Min profil och statistik, lagkopplingar,
  klubbens utseende och publika sidor.

### 1.3 Tre saker heter "utveckling"

- Sidan **Utveckling** (`/development`, lagens utvecklingsplaner) – listad under Arbetsytor.
- Fliken **Utvecklingsplan** i Säsongsplanering.
- Paketet **Spelarutveckling** (samtal, mål, egenskaper).

### 1.4 Telefonen

- **Mer** är en påse med upp till 13 rader utan ordning efter roll.
- Arbetsytorna (de betalda paketen) nås bara via Mer.

### 1.5 Klubbarbete hänger på aktivt lag

Lagväljaren blandar lag och "Hela klubben". Klubbsidorna letar fram klubbens
kontext själva, men menyraderna styrs av vilken kontext som är aktiv.

## 2. Principer

1. **En sak – ett hem.** Varje funktion har exakt en plats. Andra ställen får
   bara visa en *att göra*-rad på Hem som leder dit, aldrig en egen menyrad.
2. **Avdelningar = grundroller.** Indelningen följer beslutspaket 14: Klubb,
   Ledare, Spelare, Vårdnadshavare, Övriga. Man ser bara avdelningar man har roll för.
3. **Inställningar ligger där de gäller.** Lagets inställningar under Laget,
   klubbens under Klubben, egna under Min zon. Inställningar-sidan blir bara app och konto.
4. **Paket syns som paket.** Ett paket man inte har visas som en rad
   "Lägg till paket", inte som halvöppna sidor.
5. **Klubben följer inte valt lag.** Har man en klubbroll finns Klubben alltid.

## 3. Föreslagen struktur

```
Hem          att göra, nästa aktivitet, kallelser (anpassat efter roll)
Kalender     oförändrad
Laget        Översikt · Trupp · Kalender · Statistik · (ledare:) Lagets inställningar
Inkorg       oförändrad
─────────────
Tränarzonen  (ledare)  Match · Träning · Säsongsplanering · Spelarutveckling
                       · Turneringar · Tacticsboard · [Lägg till paket]
Klubben      (klubbroll) avsnitt per uppdrag, se 3.3
─────────────
Min zon      Min profil · Mina barn · Mina avgifter · Mina kontrakt · Mina resor
             · Min utveckling · Mina lag och koder · Inställningar
```

### 3.1 Laget

Fyra flikar som i dag. Nytt: **Lagets inställningar** (bara för den som får
hantera laget) samlar allt som i dag ligger i Genvägar, Inställningar → Lag och
Publika sidor för laget:

- Lagprofil (bild, presentation, matchformat)
- Ledare, roller och behörigheter
- Inbjudningar, lagkod och medlemsansökningar
- Publik lagsida, liveläge och vilka aktiviteter som syns

### 3.2 Tränarzonen (ersätter Arbetsytor)

- De köpta paketen överst, ett kort per paket.
- Turneringar och Tacticsboard flyttar hit från Verktyg.
- Lagstatistik tas bort härifrån (finns i Laget).
- Sidan **Utveckling** (`/development`) tas bort helt; Säsongsplaneringens
  planer ligger kvar (se UI-04 och 4.1).

### 3.3 Klubben (ersätter Klubb + Administration + delar av Verktyg och Inställningar)

En sida med avsnitt. Varje avsnitt syns bara för den som har rättigheten.

| Avsnitt | Innehåll | Vem (beslutspaket 14) |
|---|---|---|
| Att hantera | ansökningar, förfrågningar om lag, mandat, attester, domarrapporter | alla med klubbroll |
| Medlemmar | register, familjer, avgifter, klubbkod | Klubbadmin, Registeransvarig, kassör |
| Lag och ledare | klubbens lag, ledargrupper, lagens säsongsplanering | Klubbadmin, Sportansvarig |
| Styrelse och ekonomi | styrelse, ekonomi, reseersättningar, kontrakt | styrelseposter, Ekonomiansvarig (paket Styrelse & ekonomi) |
| Kommunikation | anslag, nyhetsredaktion, publika sidor, domän | Kommunikatör, Klubbadmin |
| Domare | tillsättning, ersättning | Domaransvarig |
| Klubbens inställningar | märke, färger, verifiering, Klubbens roller, paket och abonnemang, Tacticsboard för lagen, supportens åtgärder | Klubbadmin, Fakturaansvarig |

Sidopanelens grupper **Verktyg** och **Administration** försvinner.

### 3.4 Min zon

Allt som gäller en själv, oavsett lag:

- Min profil och statistik
- **Mina barn** (vårdnadshavare): välj barn här och i profilhuvudet
- Mina avgifter, Mina kontrakt, Mina resor (flyttar från Inställningar/Verktyg)
- **Min utveckling** (spelare): samtal, mål, självskattning, enkäter
- Mina lag och koder (lagkopplingar, använd kod)
- **Inställningar**: språk, tema, kalender, notiser, integritet, radera konto

### 3.5 Vad varje grundroll ser

| Grundroll | Hem | Kalender | Laget | Inkorg | Tränarzonen | Klubben | Min zon |
|---|---|---|---|---|---|---|---|
| Spelare | ✔ | ✔ | ✔ | ✔ | | | ✔ |
| Vårdnadshavare | ✔ (barnets) | ✔ | ✔ (barnets lag) | ✔ | | | ✔ + Mina barn |
| Ledare | ✔ | ✔ | ✔ + Lagets inställningar | ✔ | ✔ | | ✔ |
| Klubb | ✔ | ✔ | om man har lag | ✔ | | ✔ | ✔ |
| Övriga | ✔ | ✔ | | ✔ | | | ✔ |

### 3.6 Telefonen

Nedre raden: **Laget · Kalender · Hem · Inkorg · Meny**. Meny öppnar samma panel
som på dator, i samma ordning (Tränarzonen, Klubben, Min zon), i stället för dagens
Mer-rutnät. Genvägar-arket (svep upp) behålls men leder bara till funktionernas
hem.

## 4. Beslut som behövs

| ID | Fråga | Förslag |
|---|---|---|
| UI-01 | Gäller "en sak – ett hem" fullt ut (inga dubbla menyrader)? | **Beslut: ja** |
| UI-02 | Namn på ledarnas avdelning | **Beslut: Tränarzonen** |
| UI-03 | Namn på den personliga avdelningen | **Beslut: Min zon** (produktägarens förslag, i linje med Tränarzonen och TeamZone) |
| UI-04 | Sidan Utveckling (`/development`) | **Beslut: tas bort helt**, se 4.1 |
| UI-05 | Klubben alltid synlig för klubbroller, oberoende av valt lag | **Beslut: ja** |
| UI-06 | Mer på telefonen ersätts av Meny (samma panel som dator) | **Beslut: ja** |
| UI-07 | Paket man saknar visas som en rad "Lägg till paket" | **Beslut: ja** |

### 4.1 Vad "ta bort helt" betyder för Utveckling

Sidan och tabellen är inte samma sak. Säsongsplanering sparar sina planer i
samma tabell, `core.development_plans` (`plan_type = 'team'`), med perioder och
mål i egna tabeller. Den gamla sidan listar alla lagplaner, alltså även
säsongsplanerna, och låter en ändra titel och fokus på dem.

Testdatabasen 2026-12-06: 7 planer, varav 2 används av Säsongsplanering, och
2 åtgärder (`core.development_actions`, används bara av den gamla sidan).
Live är inte kontrollerad än.

Borttagningen blir därför:

- Sidan, rutten `/development` (omdirigeras till Hem) och menyraden tas bort.
- `core.development_actions` och den gamla sidans RPC:er tas bort.
- Planer utan perioder och mål (bara skapade på gamla sidan) raderas.
- Säsongsplaneringens planer ligger kvar orörda.
- Assistentens område "Individuell utveckling" pekar om till Spelarutveckling.

Data raderas först efter kontroll på live och produktägarens ja.

## 5. Byggordning (små steg, var för sig driftsättbara)

1. **Städa dubbletter** – ta bort dubbla rader i sidopanel och Mer enligt 1.1.
   Ingen ny sida, bara färre vägar.
   **Byggt 2026-12-06:** Lagstatistik bara i Laget → Statistik
   (borta ur sidopanel, Mer och Arbetsytor); Mina resor bara i Inställningar
   (borta ur Verktyg); Inställningar har ingen Klubb-flik (märke, färger,
   verifiering finns på Klubb → Klubben), ingen rad Min profil och statistik
   (nås via profilhuvudet och Mer) och ingen rad Nyheter (Nyhetsredaktion i
   menyn). **Väntar till steg 3:** Abonnemang, Ekonomi, Styrelse och
   Domartillsättning ligger kvar i menyn, eftersom Klubb-sidan i dag inte
   öppnas för alla som har dem (t.ex. bara `board.read`, `club.referees.manage`
   eller `economy.read`). Publika sidor ligger kvar i menyn och Inställningar
   tills Klubben och Lagets inställningar finns. Sidopanel och Mer räknas som
   samma meny tills steg 7.
2. **Min zon** – ny avdelning; flytta Mina avgifter/kontrakt/resor/lagkopplingar
   ur Inställningar; Inställningar blir app och konto.
   **Byggt 2026-12-06:** sidan `/me` (`features/account/my_zone_page.dart`)
   med Min profil och statistik, Inställningar, Mitt i klubben (Mina avgifter,
   Mina kontrakt, Mina resor) och Mina lag och koder (lagkopplingar, Använd
   kod). Menyns fot och Mer har Min zon i stället för Inställningar och Min
   profil; Lagets knappar "Inställningar" (inget lag, ingen trupp, ingen
   profil) leder till Min zon. Inställningar har bara Personligt (språk,
   utseende, kalender, notiser, integritet, konto) och Publika sidor (flyttar
   i steg 3–4). **Senare:** Mina barn och Min utveckling behöver egen data och
   kommer med Hem per roll (steg 6).
3. **Klubben** – avsnitten i 3.3; Administration och klubbdelen av Verktyg och
   Inställningar → Klubb/Publika sidor flyttar in.
   **Byggt 2026-12-06:** Klubben öppnas för varje klubbroll i aktivt lags
   klubb (alla rättigheter i D3, lästa i klubbens egen kontext), oavsett lag.
   Flikar: Att hantera, Medlemmar, Lag och ledare (säsongsplanering, lag,
   ledargrupper), Styrelse och ekonomi (styrelse, ekonomi, reseersättningar,
   kontrakt), Kommunikation (anslag, nyhetsredaktion, publika sidor), Domare
   och Inställningar (utseende och status, roller och support, paket och
   abonnemang). Menyns Administration och klubbraderna i Verktyg är borta;
   en rad Klubben (med domarrapporternas antal) ersätter dem, likaså i Mer.
   **Kvar till steg 4:** den som publicerar för sitt lag utan klubbroll har
   Nyhetsredaktion och Publika sidor kvar i Verktyg/Mer, och Inställningar →
   Publika sidor (lagens synlighet) ligger kvar. Trygghetsansvarig saknar
   fortfarande gränssnitt. Klubbens Hem-rutor (Styrelse, Ekonomi, Domare,
   Skicka anslag) städas i steg 6.
4. **Lagets inställningar** under Laget; Genvägar leder dit.
   **Byggt 2026-12-06:** Laget har fliken Inställningar för den som hanterar
   laget (`club.admin`, `team.roster.manage`) eller publicerar för det
   (`publication.manage`). Där finns Lagprofil, Kallelser till aktiviteter och
   Spelarna ser vilka som är kallade (flyttade från Översikt), Ledare och
   roller, Inbjudningar och lagkoder och Medlemsansökningar (flyttade från
   truppens Hantera-meny) samt Publikt: Publik lagsida, Publika aktiviteter
   och Nyhetsredaktion. Publik lagsida och Nyhetsredaktion visas bara när
   publiceringen inte redan finns i Klubben → Kommunikation. Snabbvägar har en
   ruta Inställningar. Menyns Nyhetsredaktion och Publika sidor är borta ur
   Verktyg och Mer, och Inställningar (app och konto) har ingen flik Publika
   sidor. Översiktens ruta för förfrågningar ligger kvar som att göra-rad.
5. **Tränarzonen** ersätter Arbetsytor; Utveckling-sidan tas bort (UI-04, 4.1).
   **Byggt 2026-12-12:** Utveckling borttagen (b1dc98c): sidan, menyraderna
   och femte-knappsvalet; `/development` öppnar Säsongsplanering. Migration
   20270609090000 tog bort sidans funktioner, `core.development_actions` och
   gamla planer utan säsong (inget från Säsongsplanering hängde på dem).
   Arbetsytor heter Tränarzonen i meny, Mer och på sidan (`/workspaces`
   behålls). Sidan visar Paket som kort, köpta och öppna först, sedan
   skrivskyddade och sist de som inte ingår, och under Verktyg Tacticsboard
   (öppnas i Webtools) och Turneringar (`event.manage`). Menyns avsnitt
   Verktyg är borta; Tacticsboard och Turneringar ligger under Tränarzonen,
   och Turneringar finns inte längre i Mer.
6. **Hem per roll** – att göra-rader som pekar till funktionernas hem.
   **Byggt 2026-12-12** (produktägaren valde "Att göra från assistenten"):
   Hem har avsnittet Att göra med assistentens aktuella uppgifter, viktiga och
   närmast i tid först, högst fem rader och Visa alla (öppnar assistenten).
   Varje rad öppnar funktionens hem på samma sätt som assistenten; tom lista
   ger "Inget att göra just nu". Ledarnas Snabbåtgärder (Planera aktivitet,
   Hantera laget, Öppna inkorgen) är borta från Hem. Klubbens Hem har inte
   längre Att hantera eller rutorna Styrelse, Ekonomi, Domartillsättning och
   Skicka anslag – det som väntar finns i Att göra och resten i Klubben. Kvar
   på klubbens Hem: meddelanden från de publika sidorna (ingen
   assistentuppgift), Dina möten och Kommande i klubben. Genvägar-arket (svep
   upp) är oförändrat till steg 7. **Inte byggt:** Mina barn och Min
   utveckling i Min zon (behöver egen data).
   **Ändrat 2026-12-13** (produktägaren: Nästa-kortet hamnade för långt ner):
   Att göra är borta från Hem igen – det som väntar finns bara i assistenten.
   Lagets Hem visar inte heller Klubbens möten (klubbrollens möten, som redan
   står i Kommande aktiviteter). Hem börjar med Nästa-kortet; på bred skärm
   står Resten av idag och Kommande aktiviteter sida vid sida bara när båda
   finns, annars tar den ena hela bredden.
7. **Telefonens Meny** (UI-06).
   **Byggt 2026-12-12:** femte knappen heter Meny (ikon ☰) och öppnar samma
   panel som sidomenyn på dator: Huvudmeny, Tränarzonen (paket, Tacticsboard,
   Turneringar), Klubben och Min zon i foten. Mer-rutnätet är borttaget.
   Meny markeras när man står i en avdelning som inte har egen knapp.
   Genvägar-arket (svep upp på Hem) är kvar och leder bara till funktionernas
   hem. Femte-knappsvalet i inställningarna (`FifthSlot`) används inte längre
   av nedre raden och kan städas bort senare.

Steg 3–4 delar `roster_surface.dart` (7 300 rader) och `inbox_surface.dart`
(4 500 rader) efter ansvar på vägen, enligt regeln om små filer.

Gamla adresser (`/billing`, `/economy`, `/board`, `/fees`, `/trips`,
`/contracts`, `/settings` m.fl.) behålls som omdirigeringar så notiser,
assistentens uppgifter och bokmärken fortsätter fungera.
