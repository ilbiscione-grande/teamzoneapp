# Kompaktare klubbhuvud i bokningshanteraren

Datum: 2 november 2026.

Klubbhuvudet har gjorts lägre i bokningshanterarens samtliga vyer:

- Mindre klubbnamn och tätare klubbinfo på dator.
- Mindre luft ovanför klubbhuvudet och före arbetsytan.
- På mobil står bokningsknappen bredvid klubbnamnet och organisationsbytet direkt under namnet. Sekundär klubbinfo döljs i den kompakta mobilvyn.
- Bokningsknappen har kvar minst 44 pixlars höjd. Långa klubbnamn kan radbrytas.
- Kalenderns befintliga höjdanpassning använder det frigjorda utrymmet.

Endast två avgränsade stilfiler ändrades. Produktionsbygge inklusive typkontroll är godkänt. Inga bokningsregler, API:er, databasfunktioner eller paketberoenden har ändrats.

Före ändringen, uppmätt i kalenderns dagläge:

| Skärm | Klubbhuvudets höjd | Kalenderns topp | Synlig kalenderhöjd |
|---|---:|---:|---:|
| Dator 1280 × 900 | 97 px | 404 px | 449 px |
| Mobil 390 × 844 | 80 px | 561 px | 200 px |

Efter ändringen, samma skärmar och samma kalenderläge:

| Skärm | Klubbhuvudets höjd | Kalenderns topp | Synlig kalenderhöjd |
|---|---:|---:|---:|
| Dator 1280 × 900 | 47 px | 318 px | 536 px |
| Mobil 390 × 844 | 54 px | 531 px | 229 px |

På dator halverades klubbhuvudets höjd. Kalendern fick 87 pixlar mer synlig höjd, cirka 19 procent. På mobil ökade den synliga kalenderhöjden med 29 pixlar, cirka 15 procent.

Publicerad i audit/test som `build-2026-11-02-008`, SUCCEEDED/READY.

Visuell kontroll är gjord av dator- och mobilbilder. Även veckoläget ryms i den tillgängliga höjden. Klubbhuvudet har ingen horisontell överströmning vid 390 eller 320 pixlars bredd. Bokningsknappen är 44 pixlar hög och öppnade formuläret korrekt; kontrollutkastet avbröts utan att sparas.

Kontrollfliken stängdes och skärmstorleken återställdes. Användarens flikar lämnades kvar. Inga verksamhetsbokningar eller resursuppgifter ändrades.
