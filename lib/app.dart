// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Angaben der App fuer rosenweg_basis.
///
/// kennung = applicationId (Android) = Bundle-ID (iOS/macOS) = GTK-ID (Linux)
/// = Schema des Ruecksprungs (ch.rosenweg4303.stweg:/anmeldung, in Authentik
/// bei rosenweg-apps eintragen) = Paket im App-Katalog (/apps, Updater).
const appAngaben = RosenwegApp(
  kennung: 'ch.rosenweg4303.stweg',
  name: 'Rosenweg STWEG',
  ordner: 'rosenweg-stweg',
  beschreibung: 'Meine Gemeinschaft: Mitteilungen, Kontakte, Hausverwaltung und Ausschuss deiner STWEG; Mitteilungen schreiben für Ausschuss und Verwaltung.',
  quelle: 'https://github.com/Rosenweg/rosenweg-stweg',
  logo: AssetImage('assets/logo/rosenweg-stweg-512.png'),
  // Farbe des Anmeldeschirms wie der Logo-Grund (assets/logo/erzeugen.sh GRUPPE);
  // neue-app.sh setzt sie aus werkzeug/logo/flutter-apps.txt
  gruppe: RosenwegGruppe.bewohner,
  // Hoehere Farben nur, wo die App fuer diese Gruppe etwas freischaltet
  // (docs/gruppenfarbe.md), z. B. {RosenwegGruppe.verwaltung, RosenwegGruppe.technik};
  // dazu FARBEN in assets/logo/erzeugen.sh. neue-app.sh --farben setzt beides.
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
  // Blau fuer Ausschuss und Verwaltung, die Mitteilungen schreiben duerfen (Seitenrecht)
  farbRechte: {'stweg-mitteilungen'},
);

/// Zaehlt Meldungen (FCM oder eigene Verbindung), solange die App offen ist:
/// die Seiten laden dann neu (main.dart `RosenwegPush(beiNachricht: ...)`).
/// Die Vorfuehrung (`--dart-define=RW_ATTRAPPE=1` oder „Vorführung ansehen“)
/// steht in main.dart (`RosenwegVorfuehrung`).
final neueDaten = ValueNotifier<int>(0);

/// Laeuft gerade die Vorfuehrung (Play-Build „Vorführung ansehen“ oder
/// RW_ATTRAPPE=1)? Dann nichts Echtes: nichts beim System an- oder abmelden,
/// keine Erinnerungen planen, Einstellungen nur im Speicher.
bool get vorfuehrungLaeuft => rosenwegAttrappeSchalter || RosenwegVorfuehrung.laeuft.value;
