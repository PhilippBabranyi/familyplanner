# Backlog

Die eine Liste für alles, was offen, in Arbeit, erledigt oder gestrichen ist. Sie ist die Grundlage unserer Arbeit:
Jede neue Idee kommt hier hinein, jedes fertige Stück wird **im selben Pull Request** abgehakt, und am Anfang einer
Sitzung nehmen wir den nächsten Punkt von oben aus „Als Nächstes".

- Die Nummern bleiben für immer gleich (Lücken sind okay). „Mach 22, dann 21" ist also immer eindeutig.
- ★ = Wunsch des Eigentümers, zuerst zu nehmen.
- Öffentliches Repository: keine persönlichen Daten und keine echten Namen in dieser Datei (beliebige Beispiele wie „Alex").
- Alles, was Login, Zugriffsregeln (RLS), Migrationen oder echte Daten berührt, braucht die ausdrückliche Freigabe
  des Eigentümers und zuerst einen Test.

## In Arbeit

- Pull Request (Wochenstreifen): Samstag und Sonntag haben einen eigenen kühlen Ton, „heute“ und der gewählte Tag bleiben stärker; ab dem vierten Eintrag steht hinter den drei Punkten ein Plus. Mit Test, auf TestFlight prüfen.

## Als Nächstes (vorgeschlagene Reihenfolge, der Eigentümer entscheidet)

- 75: Einkaufsliste auf Englisch (gebaut, wartet auf Merge, Deploy und Build).

## Später / erst entscheiden

**76 · Punkte im Wochenstreifen nach Art färben (Idee, dem Eigentümer noch zu wild)**
In einem Satz: Jeder Punkt unter dem Tag bekommt die Farbe seiner Art (Termin, Aufgabe, Abholung, Wegbringen), damit man im Streifen schon sieht, was los ist.
- Stand: erst besprochen am 2. Januar 2027. Vorher gebaut: drei Punkte und ab dem vierten Eintrag ein Plus.
- Offen: braucht eine kleine Legende und darf nicht bunter werden als „heute“ und das rote Fragezeichen.

**56 · Verantwortungen mit festem Kümmerer (Backlog)**
In einem Satz: Dinge, die niemand terminiert (Vorsorge, Größen, Geschenke), bekommen eine feste Person, die sich kümmert und daran erinnert wird.
Dinge, die niemand terminiert (Vorsorgetermine, Kleider- und Schuhgrößen, Geschenke, Versicherungsfristen,
Schulanmeldungen), bekommen eine Person, die sich kümmert. Die App erinnert genau diese Person und zeigt, was lange
niemand angefasst hat. Erster Schritt dahin ist die Geschenk-Aufgabe bei den Anlässen (11, Schritt 2). Stand: Idee vom
27.12., vom Eigentümer ins Backlog übernommen.

**57 · Freiräume fair verteilen (Backlog)**
In einem Satz: Die App weist leise darauf hin, wenn jemand schon lange keinen freien Abend mehr hatte.
Wer hatte zuletzt einen freien Abend oder Zeit für sich? Kein Ranking und keine Kontrolle, sondern ein leiser Hinweis
(„seit drei Wochen kein freier Abend“). Hängt mit 32 (Fairness-Übersicht) zusammen. Stand: Idee vom 27.12.

**66 · „Ganzer Tag" für Termine**
In einem Satz: Termine wie ein Ausflug oder ein Brückentag brauchen keine Uhrzeit mehr und stehen oben im Tagesplan.
Gemeint: Ein Termin ohne Uhrzeit (Ausflug, Brückentag). Er steht im Tagesplan über den Terminen mit Uhrzeit.
Stand: nichts gebaut, beim Paket 5 (64) bewusst ausgelassen. Braucht eine neue Spalte (SQL, Freigabe des Eigentümers) und
Anpassungen bei Erinnerung, Morgen- und Abend-Push.

**22 · Siri und Kurzbefehle, Aktionstaste der Ultra**
In einem Satz: Ihr sprecht „Hey Siri, trag ein: Freitag 15 Uhr Zahnarzt“ oder drückt die Aktionstaste der Uhr, und es landet als Vorschlag in der Glocke.
Gemeint: „Hey Siri, trag ein: Freitag 15 Uhr Zahnarzt" geht durch denselben Text-Eingang wie das WhatsApp-Teilen und
landet als Vorschlag in der Glocke. Die Aktionstaste der Uhr öffnet mit einem Druck direkt das Diktat. Löst nebenbei
das Mikrofon-Problem (2).
Stand: nichts gebaut. Der Text-Eingang und das Diktat von der Uhr existieren schon.

**39 · Mehrere Familien (Stufe A: Freunde und Verwandte, Stufe B: öffentlich)**
In einem Satz: Auch andere Familien könnten die App nutzen, ohne dass jemand die Daten der anderen sieht.
Gemeint: Fremde Familien, komplett voneinander getrennt, nutzen dieselbe App. Zuerst Stufe A (wenige bekannte Familien,
kostenlos, per TestFlight-Einladung). Stufe B (App Store) wird dabei nicht verbaut.
Stand (02.01.2027): Bestandsaufnahme in `docs/MEHRERE-FAMILIEN.md`. Erledigt: Tests mit zwei Familien (#179, #181),
Protokoll 90 Tage und Löschen mit der Familie (#180), Login gehärtet, Limit pro Familie beim Mail-Eingang (#188),
keine Fehlertexte im Digest (#189), Zugriffe der CI festgenagelt (#187). Offen: Supabase Pro, Konto löschen und Datenexport
in der App, Schutz vor bekannten Passwörtern, Einladung und Anlegen neuer Familien ohne Handarbeit, Zeitzone pro Familie
und die rechtlichen Punkte (Datenschutz, KI-Übermittlung in die USA). Neue Familien legt der Eigentümer vorerst von Hand an.

> Aus demselben Security-Check (31.12.2026) sind bereits erledigt: H3 (Trennungstests, PR #179),
> H1 (Protokoll 90 Tage + Löschen mit der Familie, PR #180) und M1 (Login gehärtet). H2 (Repo privat) ist
> zurückgestellt: Seit 01.01.2027 ist das Repo wegen der Actions-Minuten wieder öffentlich. Offen bleibt außerdem M5
> (Supabase Pro, Konto-Löschung und Datenexport, leaked-password-Schutz), das zum Thema „mehrere Familien" (39) gehört.

**73 · Push-Nachrichten zweisprachig**
In einem Satz: Morgen-, Abend- und Sonntagsmeldung kommen in der Sprache, die auf dem jeweiligen Gerät eingestellt ist.
Die App ist zweisprachig (72), die Meldungen vom Server werden es in Stufen. Entschieden: Die Sprache gilt pro Gerät. Das Gerät
meldet sie beim Anmelden für Push (Spalte `device_tokens.language`, Funktion `register_device(token, language)`) und
noch einmal, wenn man in der App umschaltet. Fehlt die Angabe, bleibt es Deutsch.

Übersicht Sprache (wird mit jedem PR fortgeschrieben):
- [x] App: alle Seiten, Formulare, Widgets, Uhr, Glocke, Kontakte-Import, Datum (#191 bis #198, #199)
- [x] Push-Grundlage: Gerät meldet die Sprache, Server trennt nach Sprache (Stufe 1, Pull Request #202; SQL `20270102150000_device_language.sql` läuft der Eigentümer)
- [x] Push „Neuer Eintrag" und „Termin fällt aus" auf Englisch (Stufe 1)
- [x] Push Anlässe: Geburtstag, Gedenktag, Jahrestag (Stufe 2 Teil 1, #204). Der Titel der Geschenk-Aufgabe ist eine gemeinsame Aufgabe in der Datenbank: Er ist englisch, wenn alle Handys der Familie englisch sind, sonst deutsch (Pull Request #211).
- [x] Push Erinnerungen: Aufgaben (Vorabend, überfällig), Termine, Abholung, Wegbringen, „Gleich geht's los" (Stufe 2 Teil 1, #204)
- [x] Push Monatsrückblick (Stufe 2 Teil 1, #204)
- [x] App: Sprachwechsel wird nur einmal an den Server gemeldet (2 Sekunden warten, nur senden, wenn es Neuigkeit ist) und die App meldet sich auch an, wenn das SQL noch fehlt (Reihenfolge SQL und TestFlight egal) (Pull Request #207)
- [x] Push Morgen-, Abend- und Sonntagsmeldung mit Wetterzeile, Wochenrückblick und Familienrat-Zeilen (Stufe 2 Teil 2, Pull Request #205)
- [x] Push Vorschläge in der Glocke aus `mail-intake` und `text-intake` (Stufe 2 Teil 3, Pull Request #206). `badge-sync` schickt nur die Zahl auf dem Symbol, ohne Text. Die Fehlercodes der Diktat-Funktion sind Maschinencodes, die die App nicht anzeigt.
- [x] Wetter: Beschreibungen in beiden Sprachen (Stufe 2 Teil 2). Die Ortssuche (`language=de` bei Open-Meteo) bleibt: Sie findet nur den Ort und erscheint in keinem Text.
- [x] Systemfragen von iOS (Kamera, Kontakte, Wecker) in beiden Sprachen (`InfoPlist.strings`, folgen der Gerätesprache), Widget-Name und -Beschreibung, Hinweis „Tabelle oder Spalte fehlt" (Pull Request #211)
- [x] Regel „immer zweisprachig bauen" in CLAUDE.md aufgenommen (Pull Request #211)
- [x] Mail-Filter: englische Stichwörter für alle Postfächer eingetragen (SQL vom Eigentümer am 2. Januar 2027 ausgeführt). `daily-digest` mit englischem Geschenk-Titel deployed (2. Januar 2027, nach #211). US-Einheiten: nicht gewünscht.
- [x] SQL `20270102150000_device_language.sql` läuft (2. Januar 2027). Deploy `daily-digest`, `mail-intake`, `text-intake` von main (2. Januar 2027, nach #202, #205, #206). Jede weitere Stufe wieder auf das Wort des Eigentümers.
- Supermarkt-Überschriften, englische Suchwörter und Rezepte auf Englisch: siehe Punkt 75.
- Offen in der App: Datum und Zahlen folgen jetzt der App-Sprache (#199); prüfen mit englischen CI-Screenshots.

**74 · Push bei neuen Einträgen und Absagen**
In einem Satz: Jede neue Aufgabe und jeder neue Termin geht als Push an die anderen; eine Absage geht an die Person, der der Termin gehört.
Entschieden am 02.01.2027: Neue Einträge melden sich immer bei allen außer dem, der sie anlegt, auch wenn sie für einen selbst
oder für die Familie sind (Wunsch der Partnerin). Sagt jemand einen Termin einer anderen Person ab, bekommt diese Person
eine Meldung; sagt man den eigenen ab, kommt keine (es erscheint in der eigenen Glocke). Stand: Pull Request #201 (nur
`daily-digest`, kein SQL), gemerged und deployt am 02.01.2027.

**75 · Einkaufsliste auf Englisch: Überschriften, Einsortieren, Mengen, Rezepte**
In einem Satz: Wer die App auf Englisch nutzt, sieht die Einkaufsliste englisch, und was er englisch tippt, diktiert oder als Rezept fotografiert, landet in der richtigen Gruppe.
Entschieden am 02.01.2027 (Eigentümer): richtig einsortieren und anzeigen, keine Kompromisse; gedacht für englische Nutzer (nicht für die eigene Familie), auch bei Rezepten.
Umsetzung (Pull Request #209): Die deutschen Überschriften bleiben der gespeicherte Schlüssel (`ListHeading`), nur die Anzeige wird übersetzt (Liste, Verschieben, Formular, Vorschlag, Uhr). Englische Wörter sortieren ein (`ShoppingWords`, nur ganze Wörter, damit „minute steak" keine Nuss ist). Mengen wie „2 packs pasta", „1 lb beef", „12 pcs" werden erkannt. Rezepte: Die App sagt dem Server ihre Sprache, Namen und Einheiten kommen englisch, Zahlen mit Punkt, Hinweise englisch. Die KI-Sortierung versteht englische Artikel und schreibt die Überschriften weiter auf Deutsch (Schlüssel). Auch übersetzt: „Im Korb" / „Erledigt", „14 von 32 im Korb", „Allgemein".
- [ ] Deploy `text-intake` (Rezept-Sprache, Sortier-Hinweis) auf das Wort des Eigentümers; App mit dem nächsten TestFlight-Build
- [ ] Englische Screenshots ansehen (Einkaufsliste, Rezept)
Vorschläge in der Glocke (Pull Request #210): Die Zusammenfassung kommt in der Sprache der App der Person, die diktiert oder fotografiert. Bei Mails, die keine Person auslöst, schreibt der Server englisch, wenn alle Handys der Familie englisch sind, sonst deutsch. Der Titel bleibt in der Sprache der Mail. Deploy `text-intake` und `mail-intake` auf das Wort des Eigentümers.
Offen, bewusst nicht dabei: Umrechnung US-Einheiten (cup, lb) in metrische Einheiten gibt es nicht.

**10 · „Frag die Familie" (Family Brain)**
In einem Satz: Ihr tippt eine Frage wie „Wer holt Donnerstag ab?“ und die App antwortet aus euren Daten.
Gemeint: Fragen in normalen Worten („Wann ist das Schwimmen?", „Wer holt Donnerstag ab?") und eine Antwort aus den
Familiendaten. Offen: Was soll es genau können, welche Quellen, darf die KI selbst Einträge anlegen?
Stand: nichts gebaut. Die Lupe neben der Glocke ist mit 60 entfernt und kommt mit der Funktion zurück. Entscheidung des
Eigentümers nötig, vorher wird nichts gebaut. Die Suche über Einträge, Aufgaben und Vorschläge (früher 25) gehört dazu.

**16 · „Losfahren"-Push mit Verkehr und Standort**
In einem Satz: Die Erinnerung zum Losfahren richtet sich nach dem aktuellen Verkehr und nach dem Ort, an dem man gerade ist.
Gemeint: Die Meldung „Zeit zum Losfahren" kommt abhängig vom Verkehr und davon, wo man gerade ist.
Stand: Teilweise da: Erinnerung vor der Abholung zu einer festen Minutenzahl und der „Zeit zum Losfahren"-Hinweis
laufen schon. Verkehr und Standort fehlen.

**15 · Home-Assistant-Anbindung**
In einem Satz: Dinge aus dem Haus (Pflanzen gießen, Müllabfuhr) erscheinen im Tagesplan der App.
Gemeint: Pflanzen gießen, Müllabfuhr usw. aus Home Assistant im Tagesplan.
Stand: nur Demo-Daten, keine echte Anbindung. Vom Eigentümer am 27.12. bewusst im Backlog gelassen (gefällt ihm,
aber nicht jetzt). Eine tägliche Packliste ist nicht gewünscht.

**14 · Google-Kalender-Anbindung** (könnte später von der App ersetzt werden). Stand: nichts gebaut.
In einem Satz: Termine aus Google Kalender erscheinen auch in der App.

**11 · Geburtstage und Anlässe, Schritt 2**
In einem Satz: Anlässe bekommen noch Geschenk-Aufgaben, stehen in der Woche und lassen sich pro Person erinnern.
Schritt 1 ist fertig (siehe „Erledigt"). Offen: Anlässe in der Wochenansicht und im Sonntagsausblick, Geschenk-Aufgabe pro
Anlass (wählbar), Erinnerung pro Person statt pro Anlass, Backup. Echte Namen und Geburtstage bleiben nur in Supabase,
nie im Repository.

**12 · Reisen, verknüpft mit Aufgaben**
In einem Satz: Eine Reise ist ein eigener Eintrag mit Terminen, Packliste und Aufgaben.
Stand: nichts. Abwesenheiten mit Packlisten-Angebot gibt es (siehe Erledigt), Reisen als eigene Sache nicht.

**13 · Dokumente und Fristen als Bibliothek.** Stand: nichts gebaut.
In einem Satz: Wichtige Dokumente und ihre Fristen liegen an einem Ort und erinnern rechtzeitig.

**31 · Kontakte und Notfallseite** (Schule, Kinderarzt, Babysitter mit Nummer auf einen Blick). Daten nur in Supabase,
In einem Satz: Die wichtigsten Nummern (Schule, Kinderarzt, Babysitter) stehen auf einer Seite, die man im Notfall sofort findet.
nie im Repo. Stand: nichts.

**32 · Fairness-Übersicht** (Abholungen und Aufgaben pro Person und Monat, eine ruhige Zahl, kein Ranking). Stand: nichts.
In einem Satz: Eine ruhige Zahl zeigt, wer im Monat wie viel übernommen hat, ohne Ranking.

**33 · Abholung vorschlagen** (die App schlägt vor, wer kann, weil beim anderen ein Termin ist; legt nie selbst fest).
In einem Satz: Die App schlägt vor, wer abholen kann, weil beim anderen ein Termin liegt, und entscheidet nie selbst.
Stand: nichts.

**17 / 37 · Weitere Nutzer mit eingeschränkter Sicht und Einladungslink mit Rolle**
In einem Satz: Weitere Personen (zum Beispiel Haushaltshilfe oder Verwandte) sehen nur den Teil der App, der für sie gedacht ist.
Gemeint: z. B. Haushaltshilfe oder Verwandte sehen nur, was für sie gedacht ist. Berührt Zugriffsregeln: braucht
Freigabe und eigene Tests. Stand: nichts gebaut.

**6b · Backup direkt in iCloud Drive** (statt Dateien-App-Ordner). Braucht Einrichtung im Entwicklerportal.
In einem Satz: Das Backup landet direkt in iCloud Drive statt im Ordner der Dateien-App.

**24b · Push-Zeiten und Ruhezeiten pro Person.** Schalter pro Meldungsart gibt es; die Uhrzeiten sind für alle fest.
In einem Satz: Jede Person kann einstellen, wann sie Meldungen bekommt und wann Ruhe ist.

**3 · Uhr-Screenshots in der CI.** Braucht ein Test-Ziel für die Uhr; unklar, ob machbar.
In einem Satz: Von der Uhr-App entstehen automatisch Bilder in der Prüfung, damit man Fehler sieht, ohne die Uhr in der Hand zu haben.

## Prüfen und beobachten (kein Bauen)

- **2** Diktat von der Uhr: Mikrofon geht. Ein Satz ohne Aufgabe oder Termin (z. B. „Test Satz") führt bewusst zu keinem Vorschlag; ab #118 meldet das iPhone das. Das dreifache Auslesen ist mit #120 behoben; nach dem nächsten Build nochmal mit einem echten Satz testen (soll genau einen Vorschlag je Termin und Aufgabe geben).
- **19** Mail-Eingang nach dem Verschieben der gemeinsamen Dateien: die nächste echte Mail zeigt es.
- **5** Complication: mit dem Bau nach #128 auf der Uhr ansehen; bei einem neuen Termin soll die Zahl innerhalb weniger Minuten erscheinen.
- Auf dem Gerät (Listen): Rezept per Foto mit echtem Bild, Scrollen auf allen Seiten, Listen-Karte und Überschriften auf der Uhr, „Sortieren" auf einer echten Einkaufsliste (Vorschau, Abbrechen, Übernehmen), Einträge verschieben und umsortieren.
- Auf dem Gerät: Offline-Modus im Flugmodus, Push-Schalter, Backup-Ordner in der Dateien-App, zweites Telefon.

## Erledigt

- **72** Zweisprachige App (#191 bis #198, #199): Deutsch bleibt Standard, Englisch per Schalter oben links auf Home, gespeichert pro
  Gerät. Alle Seiten, Formulare, Widgets, Uhr, Glocke, Kontakte-Import, Datum, Wochentage und Fehlermeldungen folgen der Sprache.
  Supermarkt-Überschriften, Suchwörter und Mengen: siehe 75 (englisch gebaut). Push-Texte: siehe 73.
- **68, 69, 70** Security-Check M2, M3, M4: GitHub-Actions auf feste Commits gepinnt (#187); Stundenlimit pro Familie beim
  Mail-Eingang (#188, deployt; Token-Rotation bleibt offen); Digest-Status ohne Fehlertext (#189, deployt).
- **71** Absagen und Verschiebungen erkennen: Steht in einer Mail, einem Text oder Foto, dass ein vorhandener Termin ausfällt
  oder verlegt ist, schlägt die Glocke „Fällt aus" bzw. „Verschieben" vor statt eines zweiten Eintrags. Bei einer Serie
  ändert sich nur der eine Tag. An die KI gehen dafür Tag, Uhrzeit und Titel der nächsten fünf Wochen. Kein SQL. Erst der
  neue TestFlight-Bau, dann `mail-intake` und `text-intake` deployen. Abholzeiten sind noch nicht dabei.
- **51** Wochenrückblick (#174): Die Sonntagsmeldung bekommt eine Dankeszeile mit Zahlen („Diese Woche: 9 Aufgaben erledigt, 4× abgeholt,
  5× weggebracht. Danke euch!"), ohne Namen und ohne Vergleich. Braucht kein SQL, nur ein Deploy von `daily-digest`.
- **55** Familienrat (#175): Seite „Familienrat" unter Mehr: offene Vorschläge, überfällige Aufgaben, Tage ohne eingetragenen Fahrer
  und Anlässe der Woche auf einer Seite, jeder Block führt dorthin, wo man es erledigt. Die Sonntagsmeldung nennt „Familienrat:
  2 Vorschläge offen, 3 Aufgaben überfällig" (#174).

- **58** Wegbringen am Morgen: gleiche Funktionen wie die Abholung (Zeit pro Wochentag, Standardfahrer, Ausnahmen pro Tag,
  Erinnerung 30 Minuten vorher, Hinweis in der Morgenmeldung, Ferien und Abwesenheiten). SQL `20261228120000_dropoff.sql`
  und `daily-digest` sind eingespielt. Noch nicht dabei (nur falls gewünscht): „Mitnehmen"-Notizen, Wecker und Uhr/Widget.
- **11 (Schritt 1)** Geburtstage und Anlässe: Art (Geburtstag, Todestag, Jahrestag, sonstiges), Tag und Monat, freiwilliges
  Jahr, Erinnerung „n Tage vorher" und am Tag selbst um 8:30, Liste mit Suche und Reihenfolge („Nächste zuerst" / „A bis Z"),
  Import aus der Kontakte-App mit „Alle / Keine" und Suche, Zeile auf der Startseite. SQL und Deploy sind gelaufen.
- **50** Schneller Start ohne Ruckeln: Woche, Aufgaben und Wetter zeigen sofort den Stand vom letzten Mal, feste Größe für
  das Datum. Im Alltag geprüft (31.12.). Listen und Posteingang laden weiter beim Öffnen, das ist ein Wunsch, kein Fehler.
- **49 / 49b** Erinnerung für Aufgaben: einen Tag vor Fälligkeit und, wenn sie überfällig sind, an den ersten drei Tagen
  danach („Seit gestern überfällig"), jeweils abends ab 18:00, nur an die zuständige Person (oder die Familie), nicht bei
  Abwesenheit (#156, #177). Braucht kein SQL, nur ein Deploy von `daily-digest`. Eine einstellbare Zeit ist nicht nötig.
- **48b** Erinnerung pro Termin einstellbar (keine, 15 oder 30 Minuten, 1 oder 2 Stunden, 1 Tag; Voreinstellung 1 Stunde).
  Eigene Zeit und mehrere Erinnerungen pro Termin sind nicht nötig (Entscheidung 31.12.).
- **30** Wetter in Morgen- und Abend-Push (#151), Sonntagsmeldung mit Regen-, Frost- und Hitzetagen (#154), Wetterzeile in der
  App auf Startseite und Woche, Termine mit Ort zeigen das Wetter am Ort. Die Orte stehen nur in Supabase (`family_places`).

- **67** Design-Paket 7, Feinschliff (#173): Das Aufgaben-Formular ist so kurz wie das Termin-Formular (Was, Bis wann, Wer macht
  das, der Rest je eine Zeile unter „Mehr, nur wenn nötig"), auch die anderen Formulare nutzen dieselben Bausteine. Eine
  Schrift ohne Serifen, sieben feste Größen statt fünfzehn, zwei Formen statt fünf Eckenrundungen; der Linter lässt nichts
  anderes mehr zu. Mehr Luft unter dem Namen jeder Seite, zwischen den Tagen der Woche und zwischen den Personen der Aufgaben.
- **59** Redesign und Review der Oberfläche: Durchsicht am 28.12., umgesetzt in den Paketen 60 bis 65 und 67. Die Regeln daraus
  stehen als Leitplanken in `CLAUDE.md` („App look and feel").
- **65** Design-Paket 6, Aufgaben mit einer Zeile (#172): Jede Aufgabe ist eine Zeile mit Kreis, Titel und Fälligkeit, sortiert
  nach Fälligkeit; „überfällig seit Freitag" steht oben und ist rot. Neue Aufgaben stehen unter „Wer macht das?"
  untereinander, ein Tipp auf den Kreis einer Person gibt sie weiter. Löschen geht sofort und lässt sich auf jeder Seite mit
  „Rückgängig" zurückholen, auch bei Einträgen einer Liste und Anlässen; gefragt wird nur bei einer ganzen Liste, einer Serie
  und einer Abwesenheit. Umbenennen, Kopieren und Löschen einer Liste liegen in der Liste unter „⋯", eine Abwesenheit lässt
  sich in ihrem Formular löschen.
- **64** Design-Paket 5, Schnell eintragen (#171): In Listen ein festes Eingabefeld unten, die Eingabetaste legt an und bleibt
  offen; Mengen erkennt es selbst („500 g Tomaten", „Eier 6x"). Das Plus zeigt auf jeder Seite dasselbe Menü, dazu Foto,
  kopierter Text und Rezept. Das Termin-Formular fragt Titel, Wann und Für wen, der Rest ist je eine Zeile. Links und Schalter
  sind grün statt blau. „Ganzer Tag" ist jetzt Punkt 66.
- **63** Design-Paket 4, Woche am Stück (#169): eine durchlaufende Liste von heute bis Sonntag, die Tagesleiste springt zum Tag
  und markiert beim Scrollen, was oben steht. Wegbringen und Abholung sind normale Zeilen, Antippen öffnet ein Blatt für
  diesen Tag, „Wer holt ab?" steht als Knopf in der Zeile. Aufgaben lassen sich dort abhaken, „Fällt aus" gibt es auch beim
  Wischen. Regelzeiten und Ferien liegen unter „⋯". Der Name jeder Seite steht auf Höhe der Glocke (`PageTitle`).
- **62** Design-Paket 3, Home zum Handeln (#168): „Wer holt ab?" und „Wer bringt weg?" mit einem Knopf pro Person, eine Frage auf
  einmal. Die nächsten drei Einträge lassen sich antippen, Aufgaben abhaken; was vorbei oder erledigt ist, verschwindet. Die
  Karte verdeckt nie einen Samen. Die Samen tragen Neuigkeiten, „Anlässe" statt „Mehr", „Einkauf" öffnet die Einkaufsliste
  direkt, solange dort etwas offen ist
- **61** Design-Paket 2, Merken, wo ich war (#167): Beim Wechsel der Seite bleiben die offene Liste, der gewählte Tag und
  die Scrollposition erhalten. Zurückwischen vom linken Rand geht überall, wo es ein Zurück gibt. Tippen auf die offene Seite
  führt an ihren Anfang (Woche: heute). Am nächsten Tag zeigt die Woche wieder heute
- **60** Design-Paket 1, Aufräumen (#166): Alle Namen immer im Menü, das Plus auf jeder Seite an derselben Stelle, keine Lupe
  und keine Ankündigungen ohne Funktion, lesbare Zahl an der Glocke, Knöpfe mindestens 44 Punkte groß, Abmelden fragt nach,
  ein Wort pro Sache (Abholung, Sichern, Niemand). `daily-digest` ist deployt
- **48** Erinnerung vor Terminen (einfache Variante): 60 Minuten vor einem Termin kommt eine Push („⏰ Gleich: Zahnarzt",
  mit Uhrzeit, Ort und Notiz). Termin für eine Person: nur diese Person. Termin für „Alle" oder für ein Kind ohne Handy:
  die ganze Familie. Nicht bei ausgefallenen Terminen und nicht, wenn die Person abwesend ist. Der Wecker bleibt
  unverändert. Eigener Schalter „Terminerinnerung" bei den Mitteilungen. Spalte `events` und Protokoll-Eintrag per SQL
  (Migration `20261222230000_event_reminder.sql`); `daily-digest` muss deployt werden
- **47** Ort bei Terminen (#152): Feld „Ort" im Termin-Formular, der Ort steht in der Woche am Termin, im Backup und kommt
  beim „Rückgängig" zurück. In Morgen- und Abend-Push steht „15:30 Schwimmen @ Schwimmbad Essen", mit ☔ wenn es dort um
  die Zeit regnet. Ist der Ort der Name eines Familienorts (z. B. „Schule"), gilt der Ort dahinter. Die Abholung
  bekommt ☔, wenn es an der Schule regnet. Spalte `place` per SQL (Migration `20261222220000_calendar_item_place.sql`)
- **30 (Teil 1)** Wetterzeile für „Zuhause" in Morgen- und Abend-Push (#151); Tabelle `family_places` per SQL, `daily-digest` deployt
- **46** Listen archivieren statt löschen: Knopf „Archivieren" in der Liste, Wischen und Menü in der Übersicht; Archiv am Ende der Übersicht, beim Öffnen der Seite immer eingeklappt, mit „Wieder öffnen". Archivierte Listen erscheinen nicht auf der Uhr und nicht als Ziel für Rezepte. Die vier Knöpfe in der Liste stehen zu zweit nebeneinander mit kurzen Wörtern. Dazu: Listen umbenennen ging in der echten Datenbank nicht (Funktion fehlte), jetzt ja. Spalte `archived_at` per SQL (Migration `20261222140000_list_archive.sql`)
- **41** Alle Seiten sind echte, native Listen: gleiches Scrollen, Herunterziehen und Wischen überall (#138, #139). Die Leitplanken „Native first", „Gleiche Bausteine auf jeder Seite" und „Gutes Look and Feel zählt" stehen in `CLAUDE.md`; das Grundverhalten hat einen UI-Test (`NativeScrollingTests`)
- **42** Uhr zeigt die Listen statt der alten Einkaufsliste: alle Listen mit Zahl der offenen Einträge, Antippen hakt ab, Überschriften wie in der App (#140, #144)
- **43** Rezept per Foto: die KI liest die Zutaten, sie landen in einer beliebigen Einkaufsliste, Doppeltes wird zusammengelegt (`text-intake` deployt)
- **44** Einkaufslisten übersichtlich: neue Einträge bekommen automatisch die Supermarkt-Gruppe, Gruppen und „Im Korb" lassen sich einklappen (#141); Einträge unter eine andere Überschrift schieben und per Ziehen umsortieren (#142; Spalte `position` und Funktion `place_list_items` per SQL eingespielt); Knopf „Sortieren": die KI schlägt Überschriften, Reihenfolge und zusammenzulegende Doppelte vor, erst nach „Übernehmen" wird gespeichert (#143; `text-intake` deployt)
- **45** Alter Einkaufs-Code entfernt, Backup-Datei (Version 2) enthält jetzt alle Listen mit Einträgen (#145). Die Tabelle `shopping_items` bleibt unberührt
- **40** Aufgabenseite mit „Neu" und „Läuft": Neu = Aufgaben ohne Zuständigen (kleine Karten), Antippen fragt „Wer macht das?" und startet die Aufgabe bei dieser Person; Läuft nach Person gruppiert, eigene Liste zuerst, Listen einklappbar (wird gemerkt, anfangs alles offen); Fertig eingeklappt; kein „Starten", kein Personenfilter mehr (#132)
- **5** Complication auf dem Zifferblatt: Zahl der heutigen Dinge, 🚗 bei offener Abholung, größere Felder mit dem nächsten Termin (#126). Die Berechtigung (App Group) für Uhr-App und Complication fehlte im TestFlight-Bau und ist mit #128 nachgetragen; auf der Uhr noch bestätigen
- **23** Fristen aus Mails und Fotos: „bis 15.12." wird eine Aufgabe, fällig zwei Tage vorher, mit „(bis 15.12.)" im Titel (#125; `mail-intake` und `text-intake` deployt)
- **21b** Foto einer Einladung mit Eintritt an der Tageskasse gibt einen Termin mit Betrag statt Termin plus Zahlungsaufgabe (#127; `mail-intake` und `text-intake` müssen deployt werden)
- **Hell-Modus**: Die App ist immer hell, damit die Schrift im Dunkelmodus nicht weiß auf Creme wird (#129)
- **26** Terminkollision: Hat der eingetragene Fahrer einen eigenen Termin von 90 Minuten vor bis 15 Minuten nach der Abholung, warnen Morgen-, Abend- und Sonntags-Push (#123; `daily-digest` muss deployt werden)
- **34** Sonntagsausblick nennt die Tage ohne eingetragenen Fahrer („Noch niemand eingetragen: Do"), schon vorher vorhanden
- **9** Teilen-Erweiterung: Foto oder Text aus einer beliebigen App (z. B. WhatsApp) an den Familienplaner teilen; die App liest es beim nächsten Öffnen und macht Vorschläge daraus (#117)
- **21** Stufe 2: Foto teilen statt nur hochladen (#117). Stufe 1 siehe unten
- **2** Diktat von der Uhr landet auch bei geschlossener App in der Glocke (#113, auf dem Gerät bestätigt). Dazu: Meldung aufs iPhone, wenn die KI aus dem Diktat nichts macht (#118), und jedes Diktat wird nur einmal gelesen statt dreimal (#120)
- **35b** Offline-Stand folgt jeder Änderung: ein verworfener Vorschlag kommt offline nicht mehr zurück (#119)
- **21** Foto von Einladung, Brief oder Rechnung wird von der KI gelesen und als Vorschlag in die Glocke gelegt (#115, Stufe 1; Teilen aus anderen Apps = Stufe 2, mit 9)

- **4** Uhr aktualisiert sich im Hintergrund: jede Push weckt die App, die schickt die Woche an Uhr und Widget (#109; `daily-digest` muss deployt sein)

- **6** Einkaufsliste auf der Uhr: abhaken per Tippen (#106)
- **7** Abholung auf der Uhr (Karte, Fahrer, „noch niemand eingetragen")
- **8** Widget auf Home- und Sperrbildschirm (small, medium und Sperrbildschirm-Rechteck; App Group vorhanden)
- **24** ★ Push-Einstellungen pro Person: fünf Meldungsarten an/aus (#105). Uhrzeiten/Ruhezeiten: siehe 24b
- **27** Vorlagen und Checklisten: freie Listen, Packliste als Kopie, Angebot beim Anlegen einer Abwesenheit (#104)
- **29** Notizen an Terminen und Aufgaben: Formular, Uhr, Morgen-/Abend-Push (#90, #108). Fotos an Einträgen noch nicht
- **35** ★ Offline-Stand mit Hinweis (#99)
- **36** Automatisches wöchentliches Backup in den Dateien-App-Ordner (#102)
- **38** Alte Mail-Vorschläge werden nach 30 Tagen aufgeräumt
- **1, 18, 20** Geprüft und in Ordnung: Uhr-Leiste mit lesbarer Uhrzeit, Sonntags-Wochenausblick, Push für diktierte Texte
- Außerdem: Abwesenheiten (Aufgaben, Ferien, Wochenmeldung, Uhr), Hinweis-Leiste bei ausgefallener Tagesmeldung (#107),
  Rückgängig nach Löschen, Alarm-Hinweise, Texte für leere Ansichten, Status-Seite und Backup, Aufgabenfilter und
  Archiv, Monatsrückblick, Alarm „zur Uhrzeit", Text-Eingang für WhatsApp, Diktat von der Uhr als Vorschlag

## Verworfen (nicht mehr darüber nachdenken)

- Dunkelmodus und große Schrift.
- 28 Einkaufsliste mit Wiederholern (31.12.: Einkäufe sind nur gelegentlich, nicht gebraucht).
- 54 Leise Pushes (31.12.: Erinnerungen wie Bibliothekstag oder Klavierbuch sollen jede Woche kommen, auch wenn nichts abweicht).
- 52 Verfügbarkeit statt Arbeitskalender (die Arbeitskalender lassen sich nicht auslesen).
- 53 „Vielleicht"-Status bei Terminen.
- 72 KI im Sonntagsausblick (31.12.: den Ausblick gibt es schon, die KI würde ihn nur anders formulieren).

## Regeln für diese Datei

- Neue Idee: nächste freie Nummer, zuerst unter „Später", außer der Eigentümer sagt etwas anderes.
- Fertig: im selben PR nach „Erledigt" verschieben, mit PR-Nummer.
- Jeder Punkt behält seine Erklärung („Gemeint") und seinen Stand, damit man den Inhalt ohne Rückfrage versteht.
