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

- Nichts. Nächster Punkt nach Entscheidung des Eigentümers (siehe „Als Nächstes", dazu 39).

## Als Nächstes (vorgeschlagene Reihenfolge, der Eigentümer entscheidet)

**40 · Aufgaben neu gestalten: „Neu" und „Läuft"**
Gemeint: Die Aufgabenseite zeigt „Neu" (Eingang) und „Läuft" gleichzeitig, ohne umzuschalten. „Neu" sind nur Aufgaben ohne
Zuständigen, als kleine Karten in einer Reihe oben. Antippen öffnet die Auswahl „Wer macht das?"; ohne Auswahl bleibt die
Karte in „Neu". Mit der Auswahl läuft die Aufgabe sofort und wandert nach unten zu dieser Person. „Läuft" ist nach Person
gruppiert, „Fertig" ist eine eingeklappte Zeile. Wer die App benutzt, steht in „Läuft" immer zuerst („· du"), damit man
nicht an das Ende einer langen Liste scrollen muss. Jede Personenliste lässt sich per Tippen auf den Namen ein- und
ausklappen. Der Knopf „Starten" und der Personenfilter entfallen.
Stand: Entwurf B vom Eigentümer gewählt (Entwürfe in der Design-Datei, mit „Person wählen" und eingeklappter Liste).
Offen: Sollen die Listen der anderen standardmäßig offen oder zu sein, und soll die App sich das merken? Vorschlag zur
Umsetzung ohne Datenbank-Änderung: „Läuft" ergibt sich aus „hat einen Zuständigen und ist nicht fertig", „Neu" aus „hat
keinen Zuständigen". Vor dem Bauen prüfen, wo Status und Zuständiger sonst noch gelesen werden (Uhr, Push, Tagesmeldung,
Formulare). Eine Aufgabe, die gleich mit Zuständigem angelegt wird, erscheint direkt in „Läuft"; wird der Zuständige
entfernt, geht sie zurück nach „Neu". Wartet auf das Go des Eigentümers.

**30 · Wetter in der Morgen-Push**
Gemeint: „Regen, Regenjacke mitgeben" in der Morgenmeldung; passt zu „Was mitbringen".
Stand: nichts gebaut.

**28 · Einkaufsliste mit Wiederholern**
Gemeint: Artikel wie Milch oder Windeln kommen regelmäßig wieder; optional Erinnerung am Supermarkt.
Stand: Einkaufsliste gibt es (auch auf der Uhr), Wiederholer nicht.

## Später / erst entscheiden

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
Stand: Die Lupe neben der Glocke öffnet einen Platzhalter-Bildschirm. Entscheidung des Eigentümers nötig, vorher
wird nichts gebaut.

**25 · Suche** über Einträge, Aufgaben und Vorschläge. Stand: nichts. Hängt mit 10 zusammen (die Lupe).

**16 · „Losfahren"-Push mit Verkehr und Standort**
Gemeint: Die Meldung „Zeit zum Losfahren" kommt abhängig vom Verkehr und davon, wo man gerade ist.
Stand: Teilweise da: Erinnerung vor der Abholung zu einer festen Minutenzahl und der „Zeit zum Losfahren"-Hinweis
laufen schon. Verkehr und Standort fehlen.

**15 · Home-Assistant-Anbindung**
Gemeint: Pflanzen gießen, Müllabfuhr usw. aus Home Assistant im Tagesplan.
Stand: nur Demo-Daten, keine echte Anbindung.

**14 · Google-Kalender-Anbindung** (könnte später von der App ersetzt werden). Stand: nichts gebaut.

**11 · Geburtstage und Anlässe (jährlich wiederkehrend, mit Symbol und Erinnerung)**
Gemeint (Entwurf, noch nicht bestätigt): Geburtstage und ähnliche Anlässe werden einmal eingetragen und kommen jedes
Jahr wieder, mit 🎂 (Geschenk-Symbol 🎁 für die Aufgabe). Optional eine Erinnerung einige Tage vorher und ein Geschenk-
Aufgabe. Sie erscheinen in der Wochenansicht, in der Morgenmeldung und im Sonntagsausblick.
Vorschlag für die Auswahl: zwei getrennte Fragen. „Wer hat Geburtstag?" (eine Person aus dem Haushalt oder ein freier Name
wie ein Verwandter) und „Wer wird erinnert?" (eine Person, mehrere oder alle Erwachsenen; Kinder nur, wenn ausgewählt).
Stand heute: nicht möglich. Termine wiederholen nur wöchentlich nach Wochentagen, nicht jährlich; eine Uhrzeit ist Pflicht;
„Für" meint, wer den Termin hat, nicht wer Geburtstag hat; Wecker gibt es nur mit einer ausgewählten Person.
Behelf bis dahin: Einzeltermin mit 🎂 im Titel und „Für: Alle", jedes Jahr neu.
Antworten des Eigentümers (19.12.): Alle Freunde und Bekannte, nicht nur die Familie. Auch Todestage und ähnliche
Gedenktage (z. B. von einer verstorbenen Verwandten); also eine Art je Anlass: Geburtstag, Todestag, Jahrestag, sonstiges,
mit passendem Symbol (bei Todestagen ein ruhiges, kein 🎂). Geburtsjahr optional (für „wird 70"). Die Erinnerung ist pro
Person einstellbar (jede Person wählt selbst, wie viele Tage vorher). Die Geschenk-Aufgabe ist pro Anlass wählbar, nicht
automatisch. Kontakte-App als Quelle: unschlüssig, aber als Hilfe für den ersten Import willkommen (braucht Zugriffserlaubnis).
Noch offen: Standardwerte für die Erinnerung (z. B. 7 Tage vorher und am Tag selbst) und ob Gedenktage in der Morgenmeldung
leiser formuliert werden sollen.
Technik: eigene Tabelle (Anlass: Name, Monat, Tag, optional Jahr, Tage vorher, wer erinnert wird), nicht der bestehende
Kalender umgebaut, damit App, Uhr, Widget und Tagesmeldung nicht alle eine neue Wiederholungsart lernen müssen.
Berührt die Datenbank (Migration, Zugriffsregeln): braucht deine Freigabe und zuerst Tests, auch mit einer fremden
Familie. Echte Namen und Geburtstage bleiben nur in Supabase, nie im Repository.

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
- Auf dem Gerät: Offline-Modus im Flugmodus, Push-Schalter, Backup-Ordner in der Dateien-App, zweites Telefon.

## Erledigt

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
