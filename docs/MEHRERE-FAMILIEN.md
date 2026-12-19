# Mehrere Familien: Bestandsaufnahme

Stand 19.12.2026. Nur gelesen, nichts geändert. Ziel: **Stufe A** (wenige befreundete Familien, kostenlos, per
TestFlight-Einladung) jetzt, **Stufe B** (öffentlich im App Store) nicht verbauen.

Das ist keine Rechtsberatung. Die rechtlichen Punkte sind eine Checkliste für ein Gespräch mit einem
Datenschutzjuristen.

## Was schon gut ist (taugt für A und B)

- Zugriffsregeln (RLS) sind an allen 29 Tabellen eingeschaltet. Bei 25 prüfen die Regeln die Familie.
  Drei Tabellen sind reine Server-Tabellen ohne Regeln, die App kommt nicht heran (`device_tokens`, `digest_log`,
  `entry_push_cursor`). `push_preferences` liest nur die eigenen Zeilen.
- Die Rolle in der Familie wird zentral geprüft (`private.family_role`).
- Die drei Funktionen mit erhöhten Rechten (`register_device`, `set_push_preference`, `set_task_status`) prüfen die
  Mitgliedschaft.
- `text-intake` nimmt die Familie aus dem Login, nie aus der Anfrage, und hat ein Limit pro Familie und Stunde.
- `mail-intake` authentifiziert mit einem Token pro Postfach (nur der Hash ist gespeichert).
- `daily-digest` läuft je Familie getrennt, ein Fehler bei einer Familie stoppt die anderen nicht.
- Für fast alle Tabellen gibt es Datenbanktests mit einer fremden Familie („Other Family", „stranger").

## Lücken und Annahmen „es gibt nur eine Familie"

| # | Fund | Für A | Für B |
|---|------|-------|-------|
| 1 | `digest_status` ist eine einzige globale Zeile; jeder Angemeldete jeder Familie kann sie lesen (Fehlertext, keine Familiendaten). | ok | pro Familie machen oder nur Admins |
| 2 | Kein Test mit fremder Familie für `audit_log`. Die Zählung der Tests ist grob (Dateien, die „stranger" und den Tabellennamen nennen); pro Tabelle und pro Aktion (lesen, anlegen, ändern, löschen) nicht geprüft. | nachholen | Pflicht |
| 3 | Vier Funktionen laufen mit dem Service-Schlüssel und umgehen die Zugriffsregeln (`daily-digest`, `mail-intake`, `text-intake`, `badge-sync`). Die Trennung hängt dort nur am Code. Ob ihre Tests zwei Familien gegeneinander prüfen, ist noch nicht untersucht. | prüfen | Pflicht, mit Tests |
| 4 | Die App nimmt die **erste** Mitgliedschaft (`members.first`); `register_device` und `set_push_preference` ebenfalls. Ein Mensch in zwei Familien (z. B. Oma) geht nicht. | ok | Familie wählen |
| 5 | Keine Registrierung und keine Einladung. Familie und Mitglieder werden von Hand in der Datenbank angelegt (keine Funktion dafür gefunden). | du legst per SQL an | Onboarding bauen (Backlog 17/37) |
| 6 | Mail-Eingang läuft über ein Gmail-Skript pro Postfach. Jede Familie bräuchte ein eigenes Gmail-Konto mit Skript. | ok für ein, zwei Familien | Weiterleitungsadresse pro Familie |
| 7 | Zeitzone fest `Europe/Berlin` (Tagesmeldung, Text-Eingang, Mail-Eingang, KI-Prompt). | ok in Deutschland | pro Familie einstellbar |
| 8 | Kein „Konto und Daten löschen" und kein Datenexport in der App (es gibt nur das automatische Backup auf dem Gerät). | von Hand | Pflicht (DSGVO Art. 17, 20; Apple verlangt Löschung in der App) |
| 9 | Mail-Eingang: höchstens 10 Mails pro Aufruf, aber kein Stundenlimit pro Familie gefunden. Die KI-Kosten wachsen mit jeder Familie. | Limit nachziehen | Pflicht |
| 10 | Supabase Free: keine Sicherungen, Pause bei Inaktivität. | vorher auf Pro | Pflicht |
| 11 | `docs/privacy.html` existiert; Inhalt nicht geprüft. Für fremde Familien neu fassen. | prüfen | Pflicht |

## Regeln, damit Stufe B nicht verbaut wird

- Keine Konstante, die eine bestimmte Familie, Schule, Stadt oder Zeitzone voraussetzt. Solche Werte sind
  Einstellungen der Familie.
- Jede neue Tabelle: `family_id`, RLS-Regeln mit Familienprüfung, ein Test mit fremder Familie, **bevor** der
  Code dazu geschrieben wird.
- Jede neue Server-Funktion mit Service-Schlüssel: Familie kommt aus dem Login oder dem Token, nie aus den
  Anfragedaten, und ein Test mit zwei Familien.
- Persönliche Daten bleiben nur in Supabase, nie im Repository.
- Alles an Login, RLS und Migrationen braucht deine ausdrückliche Freigabe und zuerst einen Test.

## Rechtliche Checkliste (für den Juristen, vor der ersten fremden Familie)

- Impressum und Datenschutzerklärung in App und Store.
- Rolle klären (Verantwortlicher oder Auftragsverarbeiter), Vertrag mit den Familien.
- Auftragsverarbeitungsverträge: Supabase (Region EU prüfen), Anthropic, Apple (Push).
- KI: Inhalte von Mails, Texten und Fotos gehen an Anthropic in den USA. Information, Einwilligung (pro Familie
  abschaltbar) und Grundlage für die Übermittlung ins Drittland.
- Besondere Daten (Arzttermine, Abwesenheiten) und Daten von Kindern: wahrscheinlich Datenschutz-Folgenabschätzung.
- Verzeichnis der Verarbeitungstätigkeiten und Beschreibung der technischen Schutzmaßnahmen.
- Absender und Inhalte von Dritten in Mails.

## Reihenfolge

1. Lücken 2, 3, 9, 10 schließen (für A sinnvoll, für B nötig): Tests mit zwei Familien für alle Tabellen, Aktionen
   und Funktionen; Limit pro Familie; Supabase Pro.
2. Lücken 1, 4, 5, 6, 7, 8 (Stufe B): erst wenn B entschieden ist.
3. Rechtliches parallel mit einem Fachmann.
