# Kalender anpassad till skärmhöjden

Kalenderns ram använder nu det faktiska utrymmet under rubriker och kontroller, med plats kvar för statusförklaringen. Höjden räknas om vid ändrad fönsterstorlek, byte mellan dag och vecka samt när kalenderns kontroller ändrar höjd. Hjälptexten för den gemensamma planvyn kan fällas ut vid behov.

Tidsradernas storlek behålls. Tidigare och senare timmar rullas inne i kalendern; hela kalenderns ram ska synas direkt i normalläget.

Före ändringen låg veckokalenderns nederkant vid cirka 925 pixlar i ett 720 pixlar högt fönster, utan att sidan hade rullats.

Efter höjdanpassningen: veckokalenderns nederkant cirka 673 pixlar och statusförklaringens nederkant cirka 703 pixlar, i samma 720 pixlar höga fönster med sidans rullning på noll. Även daglägets nederkant ryms inom skärmen.

Mobilens kalenderläge får dessutom en kompakt organisationsrubrik, kortare mellanrum, ett kompakt vyval och resursval/sökning på samma rad när bredden tillåter. Dessa regler gäller endast kalenderläget på smala skärmar.

Produktionsbygge, typkontroll och samtliga 189 automatiska tester godkända. Befintliga bokningar, resurser och databasstrukturer är oförändrade.

Slutkontroll i den publicerade appen: på mobil 390 × 844 ryms både dag- och veckokalenderns ram och statusförklaring utan sidscrollning. Statusförklaringen slutar vid cirka 828 respektive 827 pixlar. På dator 1280 × 720 slutar den vid cirka 703 pixlar. Byte av vy och ändrad fönsterstorlek räknar om höjden korrekt.

![Kalendern direkt synlig på dator](booking_calendar_height_2026-11-01.jpg)

![Kalendern direkt synlig på mobil](booking_calendar_height_mobile_2026-11-01.jpg)
