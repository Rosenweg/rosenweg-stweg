// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:url_launcher/url_launcher.dart';

import 'daten.dart';

/// Ein Sprung in eine andere Funktion. Die App baut nichts nach, sie oeffnet
/// den Link: ist die Rosenweg-App dafuer installiert und fuer den Link
/// zugelassen (Android App Links, assetlinks.json), oeffnet sie sich, sonst
/// die Web-Seite.
class Sprung {
  const Sprung(this.titel, this.symbol, this.url, {this.hinweis});
  final String titel;
  final IconData symbol;
  final Uri url;
  final String? hinweis;
}

/// Sprunge, die fuer die Gemeinschaft und die Person Sinn haben (Module, Rechte).
List<Sprung> sprungeFuer(Gemeinschaft g) {
  final basis = 'https://${g.host}';
  return [
    Sprung('Termine', Icons.event_outlined, Uri.parse('$basis/')),
    if (g.dokZugang != null)
      Sprung(
        'Unterlagen',
        Icons.folder_outlined,
        Uri.parse('https://www.rosenweg4303.ch/dashboard.html'),
        hinweis: g.dokZugang == 'bewohner' ? 'Für Bewohner: Hausordnung und Hinweise' : null,
      ),
    if (g.rollen.any((r) => r != 'bewohner')) Sprung('Projekte', Icons.engineering_outlined, Uri.parse('https://www.rosenweg4303.ch/projekte.html')),
    if (!g.istMeg) Sprung('Reparatur', Icons.build_outlined, Uri.parse('https://pwa.rosenweg4303.ch/reparatur/')),
    if (g.module.contains('waschkueche')) Sprung('Waschküche', Icons.local_laundry_service_outlined, Uri.parse('$basis/waschkueche.html')),
    if (g.nr == 3) ...[
      Sprung('ZEV', Icons.solar_power_outlined, Uri.parse('$basis/pages/zev-meine-rechnungen.html')),
      Sprung('Energie', Icons.bolt_outlined, Uri.parse('https://www.rosenweg4303.ch/energie-monitor.html')),
    ],
  ];
}

/// Link oeffnen (anderes Programm). Scheitert das, bekommt die Person einen Satz.
Future<void> sprungOeffnen(BuildContext context, Uri url) async {
  var ok = false;
  try {
    ok = await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (e) {
    Protokoll.schreiben('Sprung ${url.host}', e);
  }
  if (!ok && context.mounted) zeigeMeldung(context, 'Der Link liess sich nicht öffnen: $url', fehler: true);
}

/// Anrufen oder schreiben (tel:/mailto:) – die Telefon-App uebernimmt.
Future<void> kontaktOeffnen(BuildContext context, String schema, String ziel) => sprungOeffnen(context, Uri(scheme: schema, path: ziel));
