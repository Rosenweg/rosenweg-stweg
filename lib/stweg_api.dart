// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'daten.dart';

/// Alle Aufrufe der App gegen die Haupt-API. Die Rechte prueft die API selbst
/// (lib/stweg-app.js); die App blendet nur aus, was ohnehin abgelehnt wuerde.
class StwegApi {
  StwegApi(this.sitzung);
  final RosenwegSitzung sitzung;
  RosenwegApi get api => sitzung.api;

  static List<Map<String, dynamic>> liste(Object? l) => [
    for (final e in l is List ? l : const [])
      if (e is Map<String, dynamic>) e,
  ];

  /// Gemeinschaften des Kontos und ob die Person Kooperations-Mitteilungen schreibt.
  Future<({List<Gemeinschaft> stwegs, bool kooperationSchreiben})> meine() async {
    final j = await api.objekt('/api/stweg/meine');
    final k = j['kooperation'];
    return (
      stwegs: [for (final x in liste(j['stwegs'])) Gemeinschaft.aus(x)],
      kooperationSchreiben: k is Map && k['schreiben'] == true,
    );
  }

  // ── Mitteilungen ──

  /// [alle]: auch abgelaufene (nur fuer Schreibende); [nurWichtig] fuer die Benachrichtigung.
  Future<List<Mitteilung>> mitteilungen(int nr, {bool alle = false, bool nurWichtig = false}) async {
    final q = [if (alle) 'alle=1', if (nurWichtig) 'wichtig=1'].join('&');
    final j = await api.objekt('/api/stweg/$nr/mitteilungen${q.isEmpty ? '' : '?$q'}');
    return [for (final x in liste(j['mitteilungen'])) Mitteilung.aus(x)];
  }

  Future<void> speichern(int nr, {int? id, required Map<String, Object?> felder}) async {
    if (id == null) {
      await api.post('/api/stweg/$nr/mitteilungen', felder);
    } else {
      await api.put('/api/stweg/$nr/mitteilungen/$id', felder);
    }
  }

  Future<void> loeschen(int nr, int id) => api.delete('/api/stweg/$nr/mitteilungen/$id');

  /// Bild hochladen; liefert den Markdown-Text `![](bild:<id>)`.
  Future<String> bildHochladen(int nr, DateiDaten bild) async {
    final j = await sitzung.dateien.hochladen('/api/stweg/$nr/bilder', bild);
    return j is Map && j['text'] is String ? j['text'] as String : '';
  }

  Future<DateiDaten> bild(String id) => sitzung.dateien.herunterladen('/api/stweg-bilder/$id', name: 'bild.jpg');

  // ── Kontakte, Wohnungen, Einstellplaetze ──

  Future<({List<WohnungKontakte> wohnungen, List<Kontakt> ausschuss})> kontakte(int nr) async {
    final j = await api.objekt('/api/stweg/$nr/kontakte');
    return (
      wohnungen: [
        for (final w in liste(j['wohnungen']))
          WohnungKontakte('${w['bezeichnung']}', [for (final k in liste(w['bewohner'])) Kontakt.aus(k)]),
      ],
      ausschuss: [for (final a in liste(j['ausschuss'])) Kontakt.aus(a)],
    );
  }

  /// Hausverwaltung der STWEG (oeffentlicher Eintrag, Kontaktpersonen nur angemeldet).
  Future<List<Kontakt>> verwaltung(int nr) async {
    final j = await api.objekt('/api/verwaltungen/public');
    final alle = liste(j['verwaltungen']).where((v) => v['stweg'] == nr || v['stweg'] == null).toList();
    Map<String, dynamic> kontakte = const {};
    try {
      final k = await api.objekt('/api/verwaltungen/kontakte');
      kontakte = (k['kontakte'] as Map?)?.cast<String, dynamic>() ?? const {};
    } on ApiFehler {
      // ohne Sicht auf Kontaktpersonen: nur die Firma
    }
    return [
      for (final v in alle) ...[
        Kontakt(name: '${v['firma_name']}', email: v['email'] as String?, telefon: v['telefon'] as String?, funktion: 'Hausverwaltung'),
        for (final p in liste(kontakte['${v['id']}']))
          Kontakt(name: '${p['name']}', email: p['email'] as String?, telefon: p['telefon'] as String?, funktion: p['funktion'] as String?),
      ],
    ];
  }

  /// Wohnungen mit Belegung (nur fuer Mitglieder; sonst leer, `anzahl` gesetzt).
  Future<List<Wohnung>> wohnungen(int nr) async {
    final j = await api.objekt('/api/stweg/$nr/wohnungen');
    return [for (final w in liste(j['wohnungen'])) Wohnung.aus(w)];
  }

  Future<List<Einstellplatz>> einstellplaetze() async => [for (final p in liste(await api.liste('/api/meg/einstellplaetze'))) Einstellplatz.aus(p)];

  Future<void> platzAendern(int id, Map<String, Object?> felder) => api.put('/api/meg/einstellplaetze/$id', felder);

  // ── PDF vom Server (Vermerk "vertraulich") ──

  Future<DateiDaten> pdf(String pfad, String name) => sitzung.dateien.herunterladen(pfad, name: name);
}

/// Kooperation (fester Eintrag): Gesamtausschuss, Praesident, Technik – aus den
/// oeffentlichen Endpunkten (nur Namen; Kontakt laeuft ueber die Sammeladressen).
extension KooperationApi on StwegApi {
  Future<({List<Kontakt> gesamtausschuss, Kontakt? praesident, List<Kontakt> technik})> kooperation() async {
    final a = await api.objekt('/api/public/ausschuss');
    final t = await api.objekt('/api/public/technik');
    final gesamt = <Kontakt>[];
    for (final v in StwegApi.liste(a['vertreter'])) {
      final nr = v['stweg_nummer'];
      for (final p in StwegApi.liste(v['vertreter'])) {
        gesamt.add(Kontakt(name: '${p['name']}', funktion: 'Ausschuss ${nr == 8 ? 'MEG' : 'STWEG $nr'}', email: v['email'] as String?));
      }
    }
    final p = a['praesident'];
    return (
      gesamtausschuss: gesamt,
      praesident: p is Map<String, dynamic> ? Kontakt(name: '${p['name']}', email: p['email'] as String?, funktion: 'Präsident') : null,
      technik: [for (final m in StwegApi.liste(t['mitglieder'])) Kontakt(name: '${m['name']}', funktion: 'Technik', email: 'technik@rosenweg4303.ch')],
    );
  }

  /// Naechste Termine der STWEG (GET /api/termine?stweg=N), nur Titel und Beginn.
  Future<List<({String titel, DateTime? beginn})>> termine(int nr, {int max = 3}) async {
    final j = await api.objekt('/api/termine?stweg=$nr');
    final jetzt = DateTime.now();
    final l = [
      for (final x in StwegApi.liste(j['termine']))
        (titel: '${x['title']}', beginn: DateTime.tryParse('${x['start']}')?.toLocal()),
    ].where((x) => x.beginn == null || x.beginn!.isAfter(jetzt.subtract(const Duration(hours: 3)))).toList();
    return l.take(max).toList();
  }
}
