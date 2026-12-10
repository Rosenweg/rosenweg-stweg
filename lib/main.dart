// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'abfrage.dart';
import 'app.dart';
import 'attrappe.dart';
import 'seiten/haupt.dart';

/// Abfrage im Hintergrund (Android WorkManager, iOS BGAppRefreshTask): eigener
/// Isolate, meldet still mit der bestehenden Anmeldung an, nie auf geteilten
/// Telefonen. Nur mit Opt-in je STWEG (Einstellungen in der App).
@pragma('vm:entry-point')
void hintergrund() => HintergrundAbfrage.ausfuehren(appAngaben, stwegAbfrage);

/// rosenwegStarten (rosenweg_basis): Logdatei, Fehlerfang, Anmeldung
/// (Anmeldeschirm mit Karte, QR, Konto; an Stationen still per Kerberos;
/// auf geteilten Telefonen ueber Rosenweg Geraet) und der Updater. Erst danach
/// kommt [Haupt].
///
/// push: Meldungen ueber FCM, sonst eigene Verbindung (rosenweg_basis
/// docs/push.md). Jede Meldung stoesst die Abfrage sofort an; bei offener App
/// laedt die Ansicht neu ([neueDaten]).
///
/// vorfuehrung: im Play-Build „Vorführung ansehen“ mit der Attrappe (erfundene
/// Daten, kein Server); RW_ATTRAPPE=1 startet gleich die Vorfuehrung.
void main() => rosenwegStarten(
  appAngaben,
  (sitzung) => Haupt(
    sitzung: sitzung,
    // Vorfuehrung (fester Transport): nichts beim System anmelden
    hintergrund: sitzung.festerTransport ? null : () => HintergrundAbfrage.anmelden(appAngaben, hintergrund),
  ),
  push: RosenwegPush(beiNachricht: (_) => neueDaten.value++),
  vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new, text: 'Beispiel-Gemeinschaften und Mitteilungen mit erfundenen Personen'),
);
