# Stäng bokningsdialoger genom att klicka utanför

Datum: 2 november 2026.

Bokningsformuläret och dialogen med bokningsdetaljer kan nu stängas genom att klicka på bakgrunden utanför dialogen.

- Klick inne i innehållet eller på dialogens inre marginal stänger inte dialogen.
- Gesten måste börja och sluta utanför dialogen. En markering eller dragning som börjar inne i dialogen och avslutas utanför stänger den inte.
- Bakgrundsklicket förs inte vidare till kalendern eller knappar under dialogen.
- Befintlig stängning med Avbryt, stängningsknapp och Escape använder samma vanliga stängningsflöde.

Verifierat automatiskt: produktionsbygge inklusive typkontroll och 203 tester. Fyra nya kontroller omfattar bakgrundsklick, klick inne i dialogen, dragning över kanten, avbruten pekargest och att ett stängningsklick inte fortplantas till underliggande vy.

Ändringen omfattar två dialogkomponenter, en gemensam händelsehanterare och dess tester. Inga databasändringar, bokningsregler eller paketberoenden ingår.

Publicerad i audit/test som `build-2026-11-02-010`, SUCCEEDED/READY.

Manuell kontroll med riktiga pekarklick i den inloggade vyn:

- Bokningsformuläret förblev öppet vid klick och textinmatning inne i formuläret, och stängdes vid klick på bakgrunden.
- Formuläret kunde öppnas på nytt. Ett bakgrundsklick över knappen Ny bokning stängde dialogen utan att aktivera den underliggande knappen eller öppna en ny dialog.
- Bokningsdetaljer för en befintlig bokning förblev öppna vid klick på dialogens inre marginal och stängdes vid klick utanför.
- Detaljdialogen kunde öppnas igen och stängas med Escape.
- Inga bokningar sparades, ändrades eller avbokades. Kontrollfliken stängdes och skärmstorleken återställdes.
