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

- **62** Design-Paket 3 (Home zum Handeln), siehe „Design-Pakete".

## Design-Pakete (60 bis 65)

Ergebnis der Durchsicht der Oberfläche vom 28.12. (Punkt 59). Farben, Pusteblume und ruhiger Stil bleiben, die Bedienung
wird auf jeder Seite gleich. Jedes Paket ist ein eigener Pull Request mit Tests und für sich nutzbar. Reihenfolge wie hier.
SQL braucht nur „Ganzer Tag" in 64. 60 und 61 sind fertig (siehe „Erledigt"). Schriftgrößen, Eckenradien und Emojis werden
Seite für Seite in 62 bis 65 vereinheitlicht, weil diese Seiten dort ohnehin neu entstehen.

**62 · Paket 3: Home zum Handeln**
Gemeint: „Wer holt ab?" mit einem Knopf pro Person direkt auf Home. Jede Zeile der Tageskarte lässt sich antippen, eigene
Aufgaben lassen sich dort abhaken. Die Karte zeigt höchstens die nächsten drei Einträge und verdeckt nie einen Samen. Die
Samen tragen Neuigkeiten („8 offen", „in 4 Tagen"); aus dem Samen „Mehr" wird „Anlässe".
Tests: Person auf Home gewählt, die Woche zeigt sie; am vollsten Tag ist jeder Samen sichtbar.
Stand: gebaut. Kein SQL, kein Deploy. Gefragt wird auch „Wer bringt … weg?", immer nur eine Frage auf einmal, die frühere
zuerst. Was vorbei oder erledigt ist, verlässt die Karte; Aufgaben ohne Uhrzeit stehen hinter den Terminen. Der Samen der
Listen heißt „Einkauf" und öffnet die Einkaufsliste direkt, solange dort etwas offen ist, sonst „Listen". Anlässe stehen ab
14 Tagen vorher am Samen. Die Wochensumme fürs Bargeld steht nur noch in der Woche, auf Home steht der Betrag am Eintrag.
Die Zeile (`EntryRow`) ist der gemeinsame Baustein für 63 und 65.

**63 · Paket 4: Woche am Stück**
Gemeint: Eine durchlaufende Liste von Montag bis Sonntag statt eines einzelnen Tages, die Tagesleiste springt zum Tag.
Wegbringen und Abholung sind normale Zeilen nach Uhrzeit, Antippen öffnet alles für diesen Tag (Person, Zeit, Mitnehmen,
entfällt). Aufgaben haben einen leeren Kreis und lassen sich dort abhaken. „Fällt aus" gibt es auch beim Wischen. Ein Tag ohne
eingetragene Person zeigt ein Fragezeichen statt nur eines farbigen Punkts.
Das Datumsfeld der Woche (noch unter 44 Punkten hoch) wird dabei groß genug.
Tests: Der erste Termin ist ohne Scrollen sichtbar; Abhaken in der Woche erledigt die Aufgabe. Stand: nichts gebaut.

**64 · Paket 5: Schnell eintragen**
Gemeint: In Listen ein festes Eingabefeld unten, die Eingabetaste legt an und bleibt offen. Das Plus zeigt auf jeder Seite
dasselbe Menü, dazu Foto, kopierter Text und Rezept (bisher in der Glocke). Das Termin-Formular fragt zuerst Titel, Wann und
Für wen, der Rest ist eingeklappt. „Ganzer Tag" braucht eine neue Spalte (SQL, Freigabe) und kann später kommen.
Tests: Drei Artikel nacheinander, ohne dass sich etwas schließt; dasselbe Menü auf allen Seiten. Stand: nichts gebaut.

**65 · Paket 6: Aufgaben mit einer Zeile**
Gemeint: Alle Aufgaben sehen gleich aus (Kreis, Titel, Fälligkeit), sortiert nach Fälligkeit, Überfälliges rot beschriftet.
Neue Aufgaben stehen untereinander statt in seitlich abgeschnittenen Kacheln, die Person wird direkt in der Zeile gewählt.
Rückgängig nach dem Löschen gibt es auch in Listen und bei Anlässen, dafür entfällt die Nachfrage. Funktionen, die es nur
über langes Drücken gibt, stehen zusätzlich sichtbar bereit (umbenennen, kopieren, Abwesenheit löschen).
Tests: Überfälliges steht oben; ein gelöschter Artikel kommt mit Rückgängig zurück. Stand: nichts gebaut.

## Als Nächstes (vorgeschlagene Reihenfolge, der Eigentümer entscheidet)

**30 · Wetter in Morgen- und Abend-Push**
Gemeint: „Regen ab 14 Uhr, Regenjacke mitgeben" in der Morgenmeldung, das Wetter für morgen in der Abendmeldung
(sonntags für die Woche). Passt zu „Was mitbringen". Orte stehen nur in Supabase (Tabelle `family_places`, Name
„Zuhause" und „Schule"), nie im Repository. Wetterdaten von einem kostenlosen Dienst ohne Schlüssel (Open-Meteo).
Stand: Morgen- und Abend-Push haben die Wetterzeile für „Zuhause" (#151). Die Sonntagabend-Push nennt die Tage mit
Regen, Frost oder Hitze („🌦️ Regen: Di, Mi · 🥶 Frost: Do", #154). In der App steht die Wetterzeile auf der Startseite
(heute) und in der Woche (für den gewählten Tag); Termine mit Ort zeigen dort das Wetter am Ort („☔ Regen zur
Terminzeit"). Die App fragt Open-Meteo selbst ab, die Orte kommen aus `family_places`. Die App-Zeile ist ohne den Rat
„Regenjacke mitgeben" (der gehört nur in die Push). Offen: Feinschliff nach dem Test auf dem Gerät.

**48b · Erinnerungszeit pro Termin einstellbar (wie bei Google Kalender oder Outlook)**
Gemeint: Im Termin wählen, wie lange vorher die Push kommt: keine, 15 oder 30 Minuten, 1 oder 2 Stunden, 1 Tag.
Voreinstellung bleibt 1 Stunde.
Stand: gebaut (PR offen). Braucht SQL (`20261223170000_event_remind_minutes.sql`, neue Spalte am Termin) und ein Deploy
von `daily-digest`. Offen: eigene Zeit frei wählen und mehrere Erinnerungen pro Termin (noch nicht entschieden).

**50 · Schnelles Starten ohne Ruckeln (gebaut)**
Beim Start zeigen Woche, Aufgaben und Wetter sofort das, was das Handy vom letzten Mal behalten hat; danach lädt die App
nach und nur Änderungen rutschen hinein. Das Datum in der Woche hat eine feste Größe (kein Zucken), die Startseite
zeigt das Jahr und bis zu sechs Zeilen. Offen: Listen und Posteingang werden noch beim Öffnen geladen.

**49 · Erinnerung für Aufgaben (einen Tag vor Fälligkeit)**
Gemeint: Eine eigene Meldung am Abend (18:00) vor dem Tag, an dem eine Aufgabe fällig ist. Aufgabe für eine Person: nur
diese Person; für alle (oder ein Kind ohne Konto): die ganze Familie. Eigener Schalter „Aufgabenerinnerung".
Stand: gebaut und deployt (#156). Braucht das SQL `20261223090000_task_reminder.sql`.
Offen: Erinnerungszeit einstellbar machen und überfällige Aufgaben (noch nicht entschieden).

**28 · Einkaufsliste mit Wiederholern**
Gemeint: Artikel wie Milch oder Windeln kommen regelmäßig wieder; optional Erinnerung am Supermarkt.
Stand: Einkaufslisten gibt es als Liste vom Typ „Einkauf" (auch auf der Uhr, mit Überschriften), Wiederholer nicht.

## Später / erst entscheiden

**51 · Wochenrückblick (ruhig, ohne Rangliste)**
Am Sonntag eine kurze Zusammenfassung, zum Beispiel „Diese Woche 4 Abholungen, 9 Aufgaben erledigt“. Soll wie ein Dank
wirken und nicht wie Kontrolle; keine Vergleiche zwischen den Personen. Passt zur Sonntagsmeldung und zum Monatsrückblick.
Stand: nichts gebaut (Idee vom 27.12.).

**52 · Verfügbarkeit statt Arbeitskalender (verworfen am 27.12.)**
Die Arbeitskalender lassen sich nicht auslesen. Statt dessen setzt jede Person pro Tag einen groben Stempel (Büro,
Homeoffice, Reise), als Wochenmuster mit Ausnahmen. Daraus schlägt die App die Abholung vor (siehe 33) und zeigt Engpässe.
Stand: vom Eigentümer verworfen.

**53 · „Vielleicht“-Status bei Terminen (verworfen am 27.12.)**
Ein Termin kann „offen“ sein (z. B. Verabredung, die andere Familie hat noch nicht zugesagt) mit einer Erinnerung zum
Nachfragen. Stand: vom Eigentümer verworfen.

**54 · Leise Pushes (Backlog, später)**
Morgenmeldung nur, wenn etwas vom Normalfall abweicht. Stand: nur eine Idee.

**55 · Familienrat-Karte am Sonntag (gefällt dem Eigentümer, Backlog)**
Offene Entscheidungen, überfällige Aufgaben und der Blick auf die Woche auf einer Karte für 10 Minuten zu zweit. Passt zu
51. Stand: nur eine Idee.

**56 · Verantwortungen mit festem Kümmerer (Backlog)**
Dinge, die niemand terminiert (Vorsorgetermine, Kleider- und Schuhgrößen, Geschenke, Versicherungsfristen,
Schulanmeldungen), bekommen eine Person, die sich kümmert. Die App erinnert genau diese Person und zeigt, was lange
niemand angefasst hat. Erster Schritt dahin ist die Geschenk-Aufgabe bei den Anlässen (11, Schritt 2). Stand: Idee vom
27.12., vom Eigentümer ins Backlog übernommen.

**57 · Freiräume fair verteilen (Backlog)**
Wer hatte zuletzt einen freien Abend oder Zeit für sich? Kein Ranking und keine Kontrolle, sondern ein leiser Hinweis
(„seit drei Wochen kein freier Abend“). Hängt mit 32 (Fairness-Übersicht) zusammen. Stand: Idee vom 27.12.

**58 · Wegbringen am Morgen (Drop-off), gleiche Funktionen wie die Abholung**
Entscheidung des Eigentümers (27.12.): Das Wegbringen soll genauso funktionieren wie die Abholung, damit man es
gewohnt ist: Zeit pro Wochentag, Standardfahrer, Ausnahmen pro Tag („brauche Unterstützung“, „nicht da“), Erinnerung
zum Losfahren, Hinweis in der Morgenmeldung, Ferien und Abwesenheiten, Hinweis wenn der Fahrer nicht kann. Echte Orte,
Zeiten und Namen stehen nur in Supabase, nie hier. Berührt die Datenbank (Migration): braucht deine Freigabe und Tests.
Stand: gebaut (28.12., Pull Request „Wegbringen"), braucht das SQL `20261228120000_dropoff.sql` und danach „Deploy"
von daily-digest. Entscheidungen: Standardzeit 8:30 an Wochentagen (kann ab 8 Uhr gebracht werden, spätestens 8:30
da), Erinnerung 30 Minuten vorher, ein Standardfahrer pro Kind (zählt, wenn für einen Tag niemand eingetragen ist),
Ausnahmen pro Tag, Ferien und Abwesenheiten wie bei der Abholung. Der Schalter „Abholung" der Mitteilungen gilt auch
für das Wegbringen. Noch nicht dabei (später, falls gewünscht): „Mitnehmen"-Notizen, Wecker und Uhr/Widget für das
Wegbringen.

**59 · Redesign und Review der Oberfläche (Backlog)**
Die ganze App einmal mit frischem Blick durchgehen: einheitliche Abstände und Schriften, Startseite, Woche, Aufgaben,
Listen, Mehr; ruhiges, klares Bild nach den Apple-Standards. Mit Screenshots aus der CI als Grundlage und kleinen
Schritten statt einem großen Umbau. Stand: Durchsicht am 28.12. gemacht, Umsetzung in den Design-Paketen 60 bis 65.

**22 · Siri und Kurzbefehle, Aktionstaste der Ultra**
Gemeint: „Hey Siri, trag ein: Freitag 15 Uhr Zahnarzt" geht durch denselben Text-Eingang wie das WhatsApp-Teilen und
landet als Vorschlag in der Glocke. Die Aktionstaste der Uhr öffnet mit einem Druck direkt das Diktat. Löst nebenbei
das Mikrofon-Problem (2).
Stand: nichts gebaut. Der Text-Eingang und das Diktat von der Uhr existieren schon.

**39 · Mehrere Familien (Stufe A: Freunde und Verwandte, Stufe B: öffentlich)**
Gemeint: Fremde Familien, komplett voneinander getrennt, nutzen dieselbe App. Zuerst Stufe A (wenige bekannte Familien,
kostenlos, per TestFlight-Einladung). Stufe B (App Store) wird dabei nicht verbaut.
Stand: Bestandsaufnahme gemacht, siehe `docs/MEHRERE-FAMILIEN.md`. Die Trennung per RLS steht grundsätzlich; offen sind
vor allem Tests mit zwei Familien für die Server-Funktionen, ein Limit pro Familie, Einladung und Löschung/Export,
und die rechtlichen Punkte (Datenschutz, KI-Übermittlung in die USA). Entscheidung des Eigentümers vor dem Bauen.

**10 · „Frag die Familie" (Family Brain)**
Gemeint: Fragen in normalen Worten („Wann ist das Schwimmen?", „Wer holt Donnerstag ab?") und eine Antwort aus den
Familiendaten. Offen: Was soll es genau können, welche Quellen, darf die KI selbst Einträge anlegen?
Stand: nichts gebaut. Die Lupe neben der Glocke ist mit 60 entfernt und kommt mit der Funktion zurück. Entscheidung des
Eigentümers nötig, vorher wird nichts gebaut.

**25 · Suche** über Einträge, Aufgaben und Vorschläge. Stand: nichts. Hängt mit 10 zusammen (die Lupe, zurzeit ausgeblendet).

**16 · „Losfahren"-Push mit Verkehr und Standort**
Gemeint: Die Meldung „Zeit zum Losfahren" kommt abhängig vom Verkehr und davon, wo man gerade ist.
Stand: Teilweise da: Erinnerung vor der Abholung zu einer festen Minutenzahl und der „Zeit zum Losfahren"-Hinweis
laufen schon. Verkehr und Standort fehlen.

**15 · Home-Assistant-Anbindung**
Gemeint: Pflanzen gießen, Müllabfuhr usw. aus Home Assistant im Tagesplan.
Stand: nur Demo-Daten, keine echte Anbindung. Vom Eigentümer am 27.12. bewusst im Backlog gelassen (gefällt ihm,
aber nicht jetzt). Eine tägliche Packliste ist nicht gewünscht.

**14 · Google-Kalender-Anbindung** (könnte später von der App ersetzt werden). Stand: nichts gebaut.

**11 · Geburtstage und Anlässe (jährlich wiederkehrend, mit Symbol und Erinnerung)**
Stand: Schritt 1 gebaut (PR offen). Braucht SQL (`20261227230000_occasions.sql`: Tabelle `family_occasions`, Schalter
`occasions` bei den Push-Einstellungen) und ein Deploy von `daily-digest`. Gebaut: Anlässe mit Art (Geburtstag 🎂,
Todestag 🕯️, Jahrestag 💐, sonstiges 📅), Tag und Monat, freiwilligem Jahr („wird 46“), Erinnerung „n Tage vorher“ (pro
Anlass, Standard 7) und immer am Tag selbst um 8:30 Uhr; Todestage ruhig formuliert („Heute denken wir an dich“); der
29. Februar wird in anderen Jahren am 28. gefeiert. In der App: Mehr > Anlässe (Liste, nächster zuerst, Plus,
Bearbeiten, Wischen zum Löschen) und eine Zeile auf der Startseite für heute und die nächsten zwei Tage. Schalter
„Anlässe“ bei den Benachrichtigungen.
Kontakte-Import: „Alle wählen“ / „Keine“ (gelten für die gefundenen Kontakte), Suchfeld und Zähler (bei vielen Kontakten).
Liste der Anlässe: Suchfeld (Name, ohne Groß/Klein und Umlaute) und Umschalter „Nächste zuerst“ / „A bis Z“ (bleibt gemerkt).
Offen (Schritt 2): Anlässe in der Wochenansicht und im Sonntagsausblick, Geschenk-Aufgabe pro Anlass (wählbar),
Erinnerung pro Person statt pro Anlass, Import aus der Kontakte-App, Backup. Echte Namen und Geburtstage bleiben nur in
Supabase, nie im Repository.

**12 · Reisen, verknüpft mit Aufgaben**
Stand: nichts. Abwesenheiten mit Packlisten-Angebot gibt es (siehe Erledigt), Reisen als eigene Sache nicht.

**13 · Dokumente und Fristen als Bibliothek.** Stand: nichts gebaut.

**31 · Kontakte und Notfallseite** (Schule, Kinderarzt, Babysitter mit Nummer auf einen Blick). Daten nur in Supabase,
nie im Repo. Stand: nichts.

**32 · Fairness-Übersicht** (Abholungen und Aufgaben pro Person und Monat, eine ruhige Zahl, kein Ranking). Stand: nichts.

**33 · Abholung vorschlagen** (die App schlägt vor, wer kann, weil beim anderen ein Termin ist; legt nie selbst fest).
Stand: nichts.

**17 / 37 · Weitere Nutzer mit eingeschränkter Sicht und Einladungslink mit Rolle**
Gemeint: z. B. Haushaltshilfe oder Verwandte sehen nur, was für sie gedacht ist. Berührt Zugriffsregeln: braucht
Freigabe und eigene Tests. Stand: nichts gebaut.

**6b · Backup direkt in iCloud Drive** (statt Dateien-App-Ordner). Braucht Einrichtung im Entwicklerportal.

**24b · Push-Zeiten und Ruhezeiten pro Person.** Schalter pro Meldungsart gibt es; die Uhrzeiten sind für alle fest.

**3 · Uhr-Screenshots in der CI.** Braucht ein Test-Ziel für die Uhr; unklar, ob machbar.

## Prüfen und beobachten (kein Bauen)

- **2** Diktat von der Uhr: Mikrofon geht. Ein Satz ohne Aufgabe oder Termin (z. B. „Test Satz") führt bewusst zu keinem Vorschlag; ab #118 meldet das iPhone das. Das dreifache Auslesen ist mit #120 behoben; nach dem nächsten Build nochmal mit einem echten Satz testen (soll genau einen Vorschlag je Termin und Aufgabe geben).
- **19** Mail-Eingang nach dem Verschieben der gemeinsamen Dateien: die nächste echte Mail zeigt es.
- **5** Complication: mit dem Bau nach #128 auf der Uhr ansehen; bei einem neuen Termin soll die Zahl innerhalb weniger Minuten erscheinen.
- Auf dem Gerät (Listen): Rezept per Foto mit echtem Bild, Scrollen auf allen Seiten, Listen-Karte und Überschriften auf der Uhr, „Sortieren" auf einer echten Einkaufsliste (Vorschau, Abbrechen, Übernehmen), Einträge verschieben und umsortieren.
- Auf dem Gerät: Offline-Modus im Flugmodus, Push-Schalter, Backup-Ordner in der Dateien-App, zweites Telefon.

## Erledigt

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

## Gestrichen

- Dunkelmodus und große Schrift.

## Regeln für diese Datei

- Neue Idee: nächste freie Nummer, zuerst unter „Später", außer der Eigentümer sagt etwas anderes.
- Fertig: im selben PR nach „Erledigt" verschieben, mit PR-Nummer.
- Jeder Punkt behält seine Erklärung („Gemeint") und seinen Stand, damit man den Inhalt ohne Rückfrage versteht.
