# Återkommande bokning av flera plandelar

Publicerad i befintlig audit/testmiljö 2 november 2026 som `build-2026-11-02-001`, publicering SUCCEEDED och bygge READY.

Bokningsformuläret stöder nu återkommande bokningar även när flera resurser valts, exempelvis de tre fjärdedelar som utgör en ¾-plan. Samma förhandsvisningsflöde används som för en enskild resurs.

Varje tillfälle prövas för alla valda delar tillsammans. Om någon del är upptagen eller ligger utanför bokningsbara tider hoppas hela tillfället över. Tillfällen som bokas får en gemensam bokningsgrupp och ett gemensamt serienummer för sina delresurser. Kalenderns sammanhållna kort och befintliga seriehantering kan därför återanvändas.

Förhandsvisningen innehåller resursversioner och tillgängliga tillfällen. Om detta ändras innan bekräftelsen stoppas kommandot och en ny förhandsvisning krävs. Upprepning av samma kommando är säker och skapar inga dubbletter.

Om någon vald del kräver godkännande väntar hela serien på godkännande. Administratören kan godkänna eller avboka hela serien genom befintliga kommandon. Funktionen gäller fristående bokningsserier; den skapar inte automatiskt återkommande TeamZone-aktiviteter.

Verifiering:

- Produktionsbygge och typkontroll godkända; samtliga 194 befintliga tester godkända.
- Autentiserade databastester med återställning: tre tänkta tillfällen, konflikt på en del i ett tillfälle, två kompletta tillfällen med tre delar vardera; gemensamma grupp- och serienummer per tillfälle.
- Samma kommando skickades två gånger utan dubbletter. Avbokning av serien tog med samtliga sex delbokningar.
- En tillkommen konflikt efter förhandsvisningen stoppades utan delvis skapad serie. Obehörig användare nekades.
- Godkännandetest med bokare: en del krävde godkännande; alla sex delbokningar väntade och godkändes sedan tillsammans av administratör.
- Befintlig framtida serieplanering behöll alla tre delresurserna.
- Samtliga databasfixturer rullades tillbaka; inga tillfälliga testorganisationer finns kvar.
- Säkerhetsrådgivaren visade samma befintliga kategorier som tidigare, utan nytillkommen varning för funktionerna.
- Det publicerade formuläret kontrollerades med Konstgräset och ¾-plan. Återkommande kunde väljas och förhandsvisningen gav 13 tillfällen, varav 8 bokningsbara. Dagens konflikt och fyra tillfällen efter dispositionsperiodens slut hoppades över.
- Byte till en annan ¾-kombination tömde den gamla förhandsvisningen och krävde en ny kontroll. Formuläret avbröts därefter; ingen riktig serie skapades.

Migration: `20270124090000_booking_multi_resource_series.sql`. Inga nya tabeller eller breddade åtkomsträttigheter till resurs- och bokningstabeller behövdes. Den interna funktionen är inte direkt körbar av klientroller; förhandsvisning och skrivkommando har autentisering och organisationskontroll.

![Förhandsvisning av återkommande ¾-plan, inget sparat](booking_multi_resource_series_2026-11-02.jpg)
