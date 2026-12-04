# Tydligare Tillgänglighet

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Förbättringen

- Datum och tid väljs först, därefter kontrolleras tillgängligheten. När dagens standardtid 18:00 har passerat förväljs morgondagen.
- Sök på resursnamn, överordnad resurs, plats och övriga resursuppgifter. Filtrera på typ och lediga resurser efter kontroll.
- Resultatet skiljer uttryckligen på ledigt, upptaget, utanför bokningsbara tider, inaktivt och okänt besked. Text används tillsammans med färgmarkering.
- Summeringen gäller organisationens aktiva resurser för kontrollerat intervall. Matchantalet avser aktuellt sök- och typurval. Relaterade delar behålls som tydligt märkt sammanhang.
- En bokningsknapp visas endast när resursen är aktiv, starttiden är framtida och varje serverrad för resursen uttryckligen anger både busy=false och outside_disposition=false. Ofullständiga, saknade eller motstridiga besked räknas inte som lediga.
- Ändring av datum eller tid tar bort tidigare resultat och återställer ledig-filtret. Sena svar ignoreras med befintligt generationsskydd.
- Förklaringar visar vad som spärrar en upptagen resurs och vilka egna och överordnade tidsregler som gäller.
- Det befintliga bokningsformuläret öppnas med vald resurs, datum och tid. Den slutliga bokningen kontrolleras fortfarande av servern.
- Vyn kontrollerar intervall inom samma dag; nattbokningar kan fortsatt göras via det befintliga bokningsformuläret.

## Verifiering

- Produktionsbygget godkänt.
- Alla 179 tester godkända. Tre nya tester täcker uttryckligt ledigt besked, saknade/motstridiga flaggor samt filtrering med bevarad resurshierarki.
- Publicerad version build-2026-11-01-015, lyckad publicering. HTTP 200 och nya komponenter verifierade i auditmiljön.
- Kontrollerat 5 november 2026 kl. 18:00–19:30: nio lediga och två upptagna aktiva resurser. D-plan och omklädningsrum 3 visar respektive spärrande resurs och 17:30–19:00, utan bokningsknapp.
- Typ Plan visar fyra träffar. Ledig-filtret lämnar tre matchande planer; sökning på C-plan lämnar en.
- Boka C-plan öppnar befintligt formulär med C-plan, 5 november och 18:00–19:30. Formuläret avbröts utan sparande.
- Ändring av starttiden till 19:00 tar bort tidigare resultat, avmarkerar och inaktiverar ledig-filtret och lämnar noll resursbokningsknappar tills ny kontroll.
- Mobilkontroll vid faktisk sidbredd 375 CSS-pixlar: ingen horisontell överströmning. Datum-, tids- och sökfält samt typval har 16 px text.

## Omfattning

Utgår från build-2026-11-01-014. Fyra filer ändrades eller tillkom: resource-overview.tsx, workspace.css, availability-overview.ts och availability-overview.test.ts. Övrig publicerad källa och beroenden bevarades. Ingen schema-, API- eller bokningsregeländring.

Inga verksamhetsbokningar sparas under kontrollen. Saknade serverflaggor, motstridiga svar och resursgrupper i flera nivåer täcks av testdata; de skapas inte i verksamhetsmiljön. Mobilkontrollen använder responsiv webbläsarvy, inte en fysisk telefon.
