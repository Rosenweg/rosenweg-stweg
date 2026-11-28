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
void main() => rosenwegStarten(
  appAngaben,
  (sitzung) => Haupt(
    sitzung: sitzung,
    hintergrund: attrappe ? null : () => HintergrundAbfrage.anmelden(appAngaben, hintergrund),
  ),
  sitzung: attrappe ? RosenwegSitzung(appAngaben, transport: Attrappe()) : null,
);
