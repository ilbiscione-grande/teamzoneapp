# Hitta och hantera resurser

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Förbättringen

- Resursöversikten kan sökas på namn, överordnad resurs, plats, ägare, typ och beskrivning. Flera sökord kan kombineras.
- Filtrera samtidigt på resurstyp och aktiv/inaktiv status. Urvalet kan återställas med en knapp.
- Träffantalet räknar de resurser som matchar, separat från antalet resursgrupper.
- En träff på en delresurs behåller hela resursgruppen med överordnade delar och syskon. Relaterade resurser märks som sammanhang, så att de inte förväxlas med träffarna.
- Aktiva och inaktiva resurser summeras. Aktiv status beskriver resursens inställning; dispositionsperioder, bokningsbara tider och övriga regler gäller fortfarande.
- Ägande, dispositionsperiod, veckotider, datumundantag och kapacitet visas under ”Ägande och bokningsvillkor”. Externt disponerade resurser märks redan i den kompakta översikten.
- Delresurser får en påminnelse om att även överordnade resursers tidsvillkor gäller.
- De befintliga knapparna för att ändra en resurs och lägga till en del är kvar. En halvplan kan fortsatt innehålla egna mindre delar. Inga resurser eller delningar skapas automatiskt.

## Verifiering

- Alla 173 tester godkända. Tre nya tester täcker bevarad helplan/halvplan/fjärdedelsplan med syskon och inaktiv förälder, kombinerade typ/statusfilter samt sökning på sökväg, plats och ägare utan ändring av källdata.
- Produktionsbygget godkänt. Publicerad version build-2026-11-01-013, lyckad publicering. HTTP 200 och nya komponenter verifierade i auditmiljön.
- Plan + aktiv status ger fyra träffar av elva resurser. Sökning på ”Ränneborg C-plan” ger en träff och villkorspanelen kan öppnas.
- ”Ändra C-plan” öppnar befintligt namn och plats. Avbryt bevarar resursurvalet. ”Lägg till del av C-plan” förväljer rätt förälder, typ och plats; formuläret avbröts utan sparande.
- Inaktiv status ger ett tydligt tomt resultat. Rensa resursurval återställer alla elva resurser.
- Mobilkontroll vid faktisk sidbredd 375 CSS-pixlar: ingen horisontell överströmning. Sökfält och båda filtren har 16 px text.

## Omfattning

Utgår från publicerad build-2026-11-01-012. Fyra filer ändrades eller tillkom: admin.tsx, workspace.css, resource-admin.ts och resource-admin.test.ts. Övrig publicerad källa och beroenden bevarades. Befintligt API, revisionskontroll, databas och bokningsregler ändrades inte.

Verksamhetsdata sparas inte under kontrollen. Exempel med flera nivåer och inaktiv förälder verifieras med testdata; den valda testklubben har ännu inga sådana delresurser. Mobilkontrollen använder webbläsarens responsiva vy, inte en fysisk telefon.
