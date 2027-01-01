# Security- und Datenschutz-Notizen

Ergebnisse und Entscheidungen aus dem Security- und Datenschutz-Check vom 31.12.2026 / 01.01.2027.
Diese Datei ist der Nachschlage-Ort: Was ist geprüft, was ist bewusst so, was ist noch offen. Offene
Umbauten stehen als Backlog-Punkte (68–70 = M2–M4, M5 unter 39 „Mehrere Familien").

## Stand der Findings

- **H2 – Repo privat:** erledigt.
- **H3 – Trennung zwischen Familien bewiesen:** erledigt (Tests `tenant_isolation.test.sql`, PR #179).
- **H1 – Änderungsprotokoll (`audit_log`):** 90-Tage-Aufbewahrung (nächtlich in `daily-digest`) und Löschen
  mit der Familie (Trigger `families_erase_audit`), erledigt und live (PR #180).
- **M1 – Login gehärtet:** erledigt (siehe Supabase-Einstellungen unten).
- **M2–M4:** offen, siehe Backlog 68–70.
- **M5 (Supabase Pro, Konto-Löschung/Export, leaked-password-Schutz):** offen, gehört zu „Mehrere Familien" (39).

## Supabase-Einstellungen (Stand 01.01.2027)

Diese Einstellungen liegen im Dashboard, nicht im Repo. Hier festgehalten, damit der Soll-Zustand bekannt ist.

- **Registrierung aus** (Authentication → Sign In / Providers → Email: „Allow new users to sign up" = aus).
  Neue Mitglieder werden vom Eigentümer angelegt.
- **E-Mail-Bestätigung an** („Confirm email").
- **Mindest-Passwortlänge 10**, aktuelles Passwort bei Änderung nötig („Require current password when updating").
- **Magic Links / E-Mail-OTP aus** (die App meldet sich nur mit E-Mail + Passwort an).
- **Sessions:** „Detect and revoke compromised refresh tokens" an, Reuse-Interval 10 s, Access-Token 3600 s.
- **Auth Rate Limits:** auf dem Free-Plan fest auf Standard (nicht änderbar). Nicht genutzte Anmeldearten
  (SMS, Web3, anonym) sind als Provider ohnehin aus, daher unkritisch.
- **Konto-MFA (empfohlen):** im Supabase-Konto unter `/account/security` einschalten (Authenticator + Recovery-Codes).
  Schützt den Dashboard-Zugang – der größte Hebel. Prüfen, ob gesetzt.
- **leaked-password-Schutz:** nur im Pro-Plan verfügbar; vorgemerkt für den Pro-Umstieg (M5).

## Security Advisor – akzeptierte Warnungen (bewusst so)

Der Advisor zeigt dauerhaft diese Warnungen; sie sind geprüft und in Ordnung. Nicht jedes Mal neu untersuchen.

- **Vier `SECURITY DEFINER`-RPCs** – `register_device`, `set_occasion_days`, `set_push_preference`,
  `set_task_status`. Sie brauchen erhöhte Rechte und prüfen die Familienzugehörigkeit **intern selbst**. Ein Konto
  ohne Familie kommt nicht durch – abgesichert durch `no_family_account.test.sql` (PR #181). So gewollt, nicht
  abschaltbar (die App ruft sie als angemeldeter Nutzer auf).
- **Leaked Password Protection Disabled** – Pro-Feature, siehe oben.

## `public.rls_auto_enable()` – Event-Trigger, nur in der Live-Datenbank

- **Was:** Eine Event-Trigger-Funktion, die automatisch RLS einschaltet, sobald in `public` eine neue Tabelle
  angelegt wird (Sicherheitsnetz, damit RLS nie vergessen wird). Harmlos und nützlich.
- **Herkunft:** außerhalb der Migrationen angelegt (Dashboard/Setup-Altlast), steht **nicht im Repo**.
- **Härtung 01.01.2027:** Ausführrecht entzogen, weil der Advisor sie als „von anon/authenticated aufrufbar"
  meldete: `revoke all on function public.rls_auto_enable() from anon, authenticated, public;`. Das Verhalten
  bleibt, weil der Event-Trigger kein Ausführrecht dieser Rollen braucht.
- **Nicht droppen:** Ein Event-Trigger hängt an dieser Funktion. Würde man die Funktion löschen, ohne den
  Trigger zu entfernen, schlägt jedes künftige `CREATE TABLE` fehl.
