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

**4 · Uhr aktualisiert sich selbst, ohne dass die Telefon-App offen ist**
Gemeint: Die Uhr zeigt morgens den aktuellen Plan, auch wenn die App seit Tagen nicht geöffnet wurde. Die Uhr hat
keinen eigenen Login; deshalb weckt der Server das Telefon per Push, das Telefon lädt die Woche und schickt sie an
Uhr und Widget.
Stand: PR #109 (Push weckt die App, Hintergrund-Modus, Tests). Nach dem Merge muss `daily-digest` deployt werden.
Grenze von iOS: Eine per Hand komplett beendete App wird nicht geweckt.

## Als Nächstes (vorgeschlagene Reihenfolge, der Eigentümer entscheidet)

**22 ★ · Siri und Kurzbefehle, Aktionstaste der Ultra**
Gemeint: „Hey Siri, trag ein: Freitag 15 Uhr Zahnarzt" geht durch denselben Text-Eingang wie das WhatsApp-Teilen und
landet als Vorschlag in der Glocke. Die Aktionstaste der Uhr öffnet mit einem Druck direkt das Diktat. Löst nebenbei
das Mikrofon-Problem (2).
Stand: nichts gebaut. Der Text-Eingang und das Diktat von der Uhr existieren schon.

**21 ★ · Foto oder PDF vom Schulzettel**
Gemeint: Der Zettel wird fotografiert oder ein PDF geteilt, die KI liest ihn und macht Vorschläge (Termine, Aufgaben,
Mitbringen) in der Glocke. Dritter Eingang neben Mail und Text.
Stand: nichts gebaut. Die Mail-KI und die Glocke sind die Grundlage.

**5 · Complication auf dem Zifferblatt**
Gemeint: Nächster Termin oder „Abholung offen" direkt auf dem Zifferblatt.
Stand: nichts gebaut. Die App Group `group.de.babranyi.familyplanner` gibt es schon (das Widget nutzt sie), im
Apple-Konto ist also vermutlich nichts mehr nötig; es fehlt ein WidgetKit-Ziel für die Uhr.

**9 · WhatsApp-Teilen-Erweiterung**
Gemeint: In WhatsApp „Teilen → Familienplaner", der Text landet direkt als Vorschlag.
Stand: nicht gebaut. Der Weg über die Zwischenablage / den Text-Eingang funktioniert; die Erweiterung wird erst
gebaut, wenn der nicht reicht. Die App Group dafür ist da.

**23 · Fristen aus Mails**
Gemeint: „Anmeldung bis 15.12." wird als eigene Frist erkannt, mit Erinnerung zwei Tage vorher, nicht nur als Termin.
Stand: nichts gebaut.

**26 · Terminkollision erkennen**
Gemeint: Ist jemand für die Abholung eingetragen und hat zur selben Zeit einen Termin, kommt eine Warnung.
Stand: nichts gebaut.

**34 · Wochenvorschau mit Hinweisen auf Lücken**
Gemeint: Der Sonntagsausblick sagt auch „Dienstag: niemand für die Abholung eingetragen". Kleine Erweiterung des
bestehenden Ausblicks.
Stand: Ausblick läuft (inkl. Abwesenheiten), die Lücken-Hinweise fehlen.

**30 · Wetter in der Morgen-Push**
Gemeint: „Regen, Regenjacke mitgeben" in der Morgenmeldung; passt zu „Was mitbringen".
Stand: nichts gebaut.

**28 · Einkaufsliste mit Wiederholern**
Gemeint: Artikel wie Milch oder Windeln kommen regelmäßig wieder; optional Erinnerung am Supermarkt.
Stand: Einkaufsliste gibt es (auch auf der Uhr), Wiederholer nicht.

## Später / erst entscheiden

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

**11 · Geburtstage und Anlässe** mit Geschenkideen und „was mitbringen".
Stand: nur Demo-Daten (ein Beispiel-Geburtstag in der Woche), keine eigene Funktion.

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

- **1** Uhr-Build mit kleinerer Leiste und lesbarer Uhrzeit (PR #81) gut aussehend? Im nächsten TestFlight-Build ansehen.
- **2** Mikrofon beim Diktieren auf der Uhr: testen; der Text kommt als Vorschlag in der Glocke an.
- **18** Sonntags-Wochenausblick: ersten echten Lauf um 19 Uhr beobachten.
- **19** Mail-Eingang nach dem Verschieben der gemeinsamen Dateien: die nächste echte Mail zeigt es.
- **20** Push für diktierte Texte: kommt sie mit roter 1 an?
- Auf dem Gerät: Offline-Modus im Flugmodus, Push-Schalter, Backup-Ordner in der Dateien-App, zweites Telefon.

## Erledigt

- **6** Einkaufsliste auf der Uhr: abhaken per Tippen (#106)
- **7** Abholung auf der Uhr (Karte, Fahrer, „noch niemand eingetragen")
- **8** Widget auf Home- und Sperrbildschirm (small, medium und Sperrbildschirm-Rechteck; App Group vorhanden)
- **24** ★ Push-Einstellungen pro Person: fünf Meldungsarten an/aus (#105). Uhrzeiten/Ruhezeiten: siehe 24b
- **27** Vorlagen und Checklisten: freie Listen, Packliste als Kopie, Angebot beim Anlegen einer Abwesenheit (#104)
- **29** Notizen an Terminen und Aufgaben: Formular, Uhr, Morgen-/Abend-Push (#90, #108). Fotos an Einträgen noch nicht
- **35** ★ Offline-Stand mit Hinweis (#99)
- **36** Automatisches wöchentliches Backup in den Dateien-App-Ordner (#102)
- **38** Alte Mail-Vorschläge werden nach 30 Tagen aufgeräumt
- Außerdem: Abwesenheiten (Aufgaben, Ferien, Wochenmeldung, Uhr), Hinweis-Leiste bei ausgefallener Tagesmeldung (#107),
  Rückgängig nach Löschen, Alarm-Hinweise, Texte für leere Ansichten, Status-Seite und Backup, Aufgabenfilter und
  Archiv, Monatsrückblick, Alarm „zur Uhrzeit", Text-Eingang für WhatsApp, Diktat von der Uhr als Vorschlag

## Gestrichen

- Dunkelmodus und große Schrift.

## Regeln für diese Datei

- Neue Idee: nächste freie Nummer, zuerst unter „Später", außer der Eigentümer sagt etwas anderes.
- Fertig: im selben PR nach „Erledigt" verschieben, mit PR-Nummer.
- Jeder Punkt behält seine Erklärung („Gemeint") und seinen Stand, damit man den Inhalt ohne Rückfrage versteht.
