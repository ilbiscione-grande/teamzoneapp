# Tydligare benämningar för plandelar

Benämningar upprepar inte längre Halvplan eller Fjärdedelsplan när resursägarens namn redan börjar med den benämningen. Exempel: Konstgräset · Fjärdedelsplan B2 i stället för Konstgräset · Fjärdedelsplan · Fjärdedelsplan B2.

Ägarens egna namn behålls. Egna namn utan inledande benämning visar fortfarande omfattningen, exempelvis Halvplan · Norra halvan. Kontrollen skiljer på hela ord och längre sammansättningar och ignorerar skillnader i stora/små bokstäver. Endast visningsnamnet ändras; resurs-ID, fysiska relationer och bokad omfattning behålls. Gäller de gemensamma planalternativen i bland annat bokningsformulär, översikt och Mina bokningar.

Automatiskt: 216 tester godkända. Nya kontroller verifierar utebliven upprepning, egna namn, stora/små bokstäver, oförändrade resursval och oförändrade källnamn. Två ändrade filer: pitch-options.ts och pitch-options.test.ts. Databas, API och bokningsregler oförändrade.

Produktionsbygge med typkontroll godkänt. Publicerat i befintlig audit/testmiljö som build-2026-11-02-014, SUCCEEDED / READY. Manuellt verifierat att översikt och Mina bokningar visar Konstgräset · Fjärdedelsplan B2 respektive A2 utan upprepning. Formulärets omfattningsval visar Halvplan A/B och Fjärdedelsplan A1/A2/B1/B2. Valet Halvplan A öppnade Boka Halvplan A. Mobilbild av formuläret och datorbild av översikten granskade. Formuläret stängdes utan att skapa bokning; inga verksamhetsdata ändrades.
