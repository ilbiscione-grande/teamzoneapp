# Kalendern minns vy och resurs

Datum: 2 november 2026.

Kalendern minns nu senast valda dag-, vecko- eller listläge och den valda resursen i veckoläget. Inställningarna sparas lokalt i samma webbläsare och hålls separata per organisation.

- När man går till en annan del av bokningshanteraren och tillbaka återställs kalenderläget.
- Den valda veckoresursen bevaras tillsammans med vyn.
- Endast resurser som fortfarande visas av organisationen kan återställas. Om resursen försvunnit används Alla planer och plandelar.
- Saknade, skadade eller otillgängliga lokala inställningar hindrar inte kalendern från att fungera.
- En öppning från en aktivitet eller en specifik bokning använder sitt eget sammanhang. Återställningen görs högst en gång per organisation när kalendern öppnas, så att avslut av en aktivitetsdialog inte byter vy oväntat.

Verifierat automatiskt: produktionsbygge inklusive typkontroll och 207 tester. Fyra nya kontroller omfattar återställning av vy och resurs, resurs som inte längre är tillgänglig, skadad lokal data samt separata nycklar för organisationer.

Ändringen omfattar kalenderkomponenten, en valideringshjälpare och dess tester. Inga nya synliga texter eller kontrollrader har lagts till. Databas och bokningsregler har inte ändrats.

Publicerad i audit/test som `build-2026-11-02-011`, SUCCEEDED/READY.

Manuell kontroll i den inloggade vyn:

- Valde veckoläge och Konstgräset, öppnade Översikt och återvände till Kalender. Både veckoläget och resursvalet återställdes.
- Laddade om sidan och öppnade kalendern igen. Vecka och Konstgräset var fortfarande valda och rätt bokningar visades.
- Valde Lista, lämnade kalendern och återvände. Listläget återställdes, med `aria-selected=true` för Lista.
- Kontrollens tillfälliga val återställdes till Dag och Alla planer och plandelar. Kontrollfliken stängdes och skärmstorleken återställdes.
- Inga verksamhetsbokningar, resurser eller aktiviteter ändrades.
