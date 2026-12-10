# Rosenweg STWEG – Anleitung

Meine Gemeinschaft: Mitteilungen, Kontakte, Hausverwaltung und Ausschuss deiner STWEG; Mitteilungen schreiben für Ausschuss und Verwaltung.

## Installieren

Auf [www.rosenweg4303.ch/apps](https://www.rosenweg4303.ch/apps) die Datei für das
eigene Gerät laden. An den Rosenweg-Stationen ist die App schon da (Startmenü,
Bereich „Rosenweg“).

## Anmelden

Beim ersten Start „Mit Rosenweg-Konto anmelden“, die Rosenweg-Karte an den Leser
halten oder den QR-Code mit dem Handy bestätigen. An den Stationen geht es ohne
Eingabe (Domänenanmeldung). Auf den geteilten Telefonen meldet die Karte am
Telefon an – in der App gibt es dann kein „Abmelden“.

## Bedienung

Oben der Umschalter: deine STWEG(s), die MEG und die Kooperation. Wer mehrere
Gemeinschaften hat, tippt einfach um; die letzte Wahl bleibt. Technik und Präsident
finden die übrigen STWEGs unter „Weitere“. Die Farbe der App richtet sich nach der
höchsten Rolle: grün für Technik und Präsident, blau für Ausschuss und Verwaltung, die
Mitteilungen schreiben dürfen, sonst rot.

- **Übersicht:** Mitteilungen (angeheftete zuerst, Schilder „Wichtig“, „Eigentümer“,
  „Öffentlich“), die nächsten Termine und „Weiter zu“ – Termine, Unterlagen, Projekte,
  Reparatur, Waschküche, ZEV, Energie. Die App baut diese Funktionen nicht nach, sie
  öffnet den Link: die Rosenweg-App dafür, falls installiert, sonst die Web-Seite.
- **Kontakte:** Hausverwaltung, Ausschuss, Kontaktliste nach Wohnung mit Suche; Tippen auf
  das Telefon oder den Umschlag ruft an bzw. schreibt. „PDF“ zeigt die Liste mit dem Vermerk
  „vertraulich“ (nur ansehen). Mieter sehen wie Eigentümer Namen, Mail und Nummer der eigenen STWEG.
- **Haus:** Wohnungen (Belegung nur für Mitglieder, PDF). Bei der MEG die Einstellplätze;
  die Verwaltung der MEG ändert den Stand mit einem Tipp und druckt die Liste als PDF.
- **Kooperation:** Gesamtausschuss, Präsident, Technik (nur Namen) und Mitteilungen der Kooperation,
  die Technik und Präsident schreiben.

### Mitteilung schreiben (Ausschuss und Verwaltung der STWEG)

„Mitteilung“ unten rechts: Titel, Text in Markdown (Knöpfe für fett, kursiv, Überschrift, Liste,
Link, Vorschau), Bild einfügen, **wer sie lesen darf** (Vorgabe: Bewohner der STWEG; „Nur Eigentümer“;
„Öffentlich“ – das warnt deutlich, weil es jede Person im Internet lesen kann), „Wichtig“ (Benachrichtigung),
„Oben anheften“ und „Gültig bis“. Löschen blendet die Mitteilung aus; Fassungen bleiben im Verlauf. Das Recht heisst
`stweg-mitteilungen` (Rechteverwaltung).

### Benachrichtigungen

Konto-Menü → Einstellungen, Abschnitt „Benachrichtigungen“: je Gemeinschaft ein Schalter, standardmässig aus. Es kommen nur
Mitteilungen mit „Wichtig“. Kein Push-Dienst: Android prüft etwa alle 15 Minuten, iOS wann es dem
System passt, am Computer alle 5 Minuten bei laufender App. Antippen öffnet die Gemeinschaft.

### Geteilte Telefone

Kontakte zeigen nur interne Nummern, nichts wird zwischengespeichert, kein PDF und kein Bild-Upload
(Dateien gehen dort noch nicht), keine Benachrichtigungen. Schreiben ist erlaubt; die API
protokolliert jede Änderung (Verlauf mit Person).

## Entwickeln

`flutter test`; ohne Server: `--dart-define=RW_ATTRAPPE=1` (erfundene Daten). Bildschirmfotos nur mit
der Attrappe: `RW_FOTO=$HOME/Downloads flutter test test/bildschirmfoto_test.dart`.
