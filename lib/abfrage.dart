// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'daten.dart';
import 'stweg_api.dart';

/// Name des Speichers mit den Benachrichtigungs-Einstellungen. Eigene Datei:
/// die Oberflaeche schreibt, die Abfrage im Hintergrund (anderer Isolate) liest nur.
const einstellungsSpeicher = 'stweg-einstellungen';
const _schluessel = 'push';

/// Gemeinschaften (Nummern), bei denen die Person "wichtig" als Benachrichtigung will.
Future<Set<int>> pushLesen([AppSpeicher? speicher]) async {
  final sp = speicher ?? await AppSpeicher.app(einstellungsSpeicher);
  final v = await sp.lesen(_schluessel);
  return {for (final x in v is List ? v : const []) if (x is num) x.toInt()};
}

Future<void> pushSchreiben(Set<int> nummern, [AppSpeicher? speicher]) async {
  final sp = speicher ?? await AppSpeicher.app(einstellungsSpeicher);
  await sp.schreiben(_schluessel, nummern.toList()..sort());
}

/// Abfrage fuer Benachrichtigungen (ohne Push-Dienst, ohne ntfy): Android etwa
/// alle 15 Minuten im Hintergrund, iOS wann iOS will, am Computer alle 5
/// Minuten, solange die App laeuft. Nur Mitteilungen mit Haeckchen "wichtig"
/// und nur bei den Gemeinschaften, fuer die die Person es eingeschaltet hat
/// (Opt-in je STWEG). Antippen oeffnet die Mitteilung (`mitteilung/<stweg>/<id>`).
/// Beim ersten Lauf merkt sie sich nur den Stand.
///
/// Was nicht mehr gilt, verschwindet still aus den Benachrichtigungen
/// ([AktiveMeldungen]; Entscheid Stefan 27.12.2026). Geloescht,
/// abgelaufen, nicht mehr „wichtig“ oder fuer die STWEG ausgeschaltet = weg.
Future<void> stwegAbfrage(HintergrundKontext k) async {
  final nummern = await pushLesen();
  // Ausgeschaltete Gemeinschaften (0 = Kooperation)
  for (var nr = 0; nr <= 8; nr++) {
    if (!nummern.contains(nr)) await k.meldungen('wichtig-$nr').abgleichen(const []);
  }
  if (nummern.isEmpty) return;
  final api = StwegApi(k.sitzung);
  for (final nr in nummern) {
    final Map<String, Mitteilung> neu = {};
    try {
      for (final m in await api.mitteilungen(nr, nurWichtig: true)) {
        neu['${m.id}'] = m;
      }
    } catch (e) {
      Protokoll.schreiben('Abfrage STWEG $nr', e);
      continue;
    }
    final meldungen = k.meldungen('wichtig-$nr');
    await meldungen.abgleichen([for (final id in neu.keys) 'mitteilung-$nr-$id']);
    final geaendert = await Neuigkeiten(k.speicher, 'wichtig-$nr').vergleichen({for (final e in neu.entries) e.key: '${e.value.geaendert}'});
    for (final id in geaendert) {
      final m = neu[id];
      if (m == null) continue;
      await meldungen.zeigen(
        schluessel: 'mitteilung-$nr-$id',
        titel: m.titel,
        text: m.text.replaceAll(RegExp(r'[#*_`>\[\]]|\(bild:[0-9a-f]+\)'), '').replaceAll('\n', ' ').trim(),
        ziel: 'mitteilung/$nr/$id',
        kanal: 'wichtig',
      );
    }
  }
}
