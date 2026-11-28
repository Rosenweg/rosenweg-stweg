// SPDX-License-Identifier: GPL-3.0-or-later
/// Eine Gemeinschaft des Kontos (GET /api/stweg/meine): STWEG 1–7, die MEG (8).
class Gemeinschaft {
  const Gemeinschaft({
    required this.nr,
    required this.name,
    this.adresse = '',
    this.eigene = true,
    this.rollen = const [],
    this.schreiben = false,
    this.termineSchreiben = false,
    this.einstellplaetzeVerwalten = false,
    this.einstellplaetze = false,
    this.module = const [],
    this.dokZugang,
  });
  final int nr;
  final String name;
  final String adresse;
  final bool eigene;
  final List<String> rollen;

  /// Mitteilungen schreiben (Recht stweg-mitteilungen und Ausschuss/Verwaltung, oder Technik/Praesident)
  final bool schreiben;
  final bool termineSchreiben;
  final bool einstellplaetzeVerwalten;
  final bool einstellplaetze;
  final List<String> module;

  /// `voll`, `bewohner` oder null (Unterlagen der STWEG)
  final String? dokZugang;

  bool get istMeg => nr == 8;
  bool get eigentuemerSicht => rollen.any((r) => r != 'bewohner');

  /// Host der Web-Seite der Gemeinschaft (Sprung "Web" und App-Links).
  String get host => istMeg ? 'meg.rosenweg4303.ch' : 'stweg$nr.rosenweg4303.ch';

  factory Gemeinschaft.aus(Map<String, dynamic> j) {
    final d = j['darf'] is Map ? j['darf'] as Map : const {};
    List<String> l(Object? x) => [for (final e in x is List ? x : const []) '$e'];
    return Gemeinschaft(
      nr: (j['nr'] as num).toInt(),
      name: '${j['name'] ?? 'STWEG ${j['nr']}'}',
      adresse: '${j['adresse'] ?? ''}',
      eigene: j['eigene'] != false,
      rollen: l(j['rollen']),
      schreiben: d['mitteilungen'] == true,
      termineSchreiben: d['termine'] == true,
      einstellplaetzeVerwalten: d['einstellplaetze'] == true,
      einstellplaetze: j['einstellplaetze'] == true,
      module: l(j['module']),
      dokZugang: j['dokZugang'] as String?,
    );
  }
}

/// Kooperation: fester Eintrag neben den Gemeinschaften, Nummer 0 in der API.
const kooperationNr = 0;

enum Sichtbarkeit {
  bewohner('bewohner', 'Bewohner der STWEG', 'Bewohner'),
  eigentuemer('eigentuemer', 'Nur Eigentümer', 'Eigentümer'),
  oeffentlich('oeffentlich', 'Öffentlich (jede Person im Internet)', 'Öffentlich');

  const Sichtbarkeit(this.wert, this.text, this.kurz);
  final String wert;
  final String text;
  final String kurz;
  static Sichtbarkeit aus(Object? w) => values.firstWhere((s) => s.wert == w, orElse: () => bewohner);
}

class Mitteilung {
  const Mitteilung({
    required this.id,
    required this.stweg,
    required this.titel,
    required this.text,
    this.sichtbarkeit = Sichtbarkeit.bewohner,
    this.wichtig = false,
    this.angeheftet = false,
    this.gueltigBis,
    this.erstellt,
    this.geaendert,
    this.von,
    this.abgelaufen = false,
  });
  final int id;
  final int stweg;
  final String titel;
  final String text;
  final Sichtbarkeit sichtbarkeit;
  final bool wichtig;
  final bool angeheftet;
  final String? gueltigBis;
  final DateTime? erstellt;
  final DateTime? geaendert;
  final String? von;
  final bool abgelaufen;

  factory Mitteilung.aus(Map<String, dynamic> j) => Mitteilung(
    id: (j['id'] as num).toInt(),
    stweg: (j['stweg'] as num?)?.toInt() ?? 0,
    titel: '${j['titel'] ?? ''}',
    text: '${j['text'] ?? ''}',
    sichtbarkeit: Sichtbarkeit.aus(j['sichtbarkeit']),
    wichtig: j['wichtig'] == true,
    angeheftet: j['angeheftet'] == true,
    gueltigBis: j['gueltig_bis'] as String?,
    erstellt: DateTime.tryParse('${j['erstellt']}')?.toLocal(),
    geaendert: DateTime.tryParse('${j['geaendert']}')?.toLocal(),
    von: j['von'] as String?,
    abgelaufen: j['abgelaufen'] == true,
  );
}

class Kontakt {
  const Kontakt({required this.name, this.email, this.telefon, this.rolle, this.funktion});
  final String name;
  final String? email;
  final String? telefon;
  final String? rolle;
  final String? funktion;

  factory Kontakt.aus(Map<String, dynamic> j) => Kontakt(
    name: '${j['name'] ?? ''}',
    email: _t(j['email']),
    telefon: _t(j['telefon']),
    rolle: _t(j['rolle']),
    funktion: _t(j['funktion']),
  );
}

String? _t(Object? x) => x == null || '$x'.trim().isEmpty ? null : '$x'.trim();

/// Kontakte einer Wohnung.
class WohnungKontakte {
  const WohnungKontakte(this.bezeichnung, this.kontakte);
  final String bezeichnung;
  final List<Kontakt> kontakte;
}

class Wohnung {
  const Wohnung({required this.bezeichnung, this.stockwerk, this.zimmer, this.flaeche, this.bewohntVon, this.besonderheiten, this.wertquote, this.typ});
  final String bezeichnung;
  final String? stockwerk;
  final String? zimmer;
  final String? flaeche;
  final String? bewohntVon;
  final String? besonderheiten;
  final String? wertquote;
  final String? typ;

  factory Wohnung.aus(Map<String, dynamic> j) {
    final z = j['wertquote_zaehler'], n = j['wertquote_nenner'];
    return Wohnung(
      bezeichnung: '${j['bezeichnung'] ?? ''}',
      stockwerk: _t(j['stockwerk']),
      zimmer: _t(j['zimmer']),
      flaeche: _t(j['flaeche_m2']),
      bewohntVon: _t(j['bewohnt_von']),
      besonderheiten: _t(j['besonderheiten']),
      wertquote: z != null && n != null ? '$z/$n' : null,
      typ: _t(j['typ']),
    );
  }
}

class Einstellplatz {
  const Einstellplatz({required this.id, required this.nr, required this.typ, required this.status, this.name, this.email, this.notiz});
  final int id;
  final String nr;
  final String typ;
  final String status;
  final String? name;
  final String? email;
  final String? notiz;

  factory Einstellplatz.aus(Map<String, dynamic> j) => Einstellplatz(
    id: (j['id'] as num).toInt(),
    nr: '${j['platz_nr']}',
    typ: '${j['typ']}',
    status: '${j['status']}',
    name: _t(j['zugeordnet_name']),
    email: _t(j['zugeordnet_email']),
    notiz: _t(j['notizen']),
  );

  static const statusText = {'frei': 'frei', 'zu_vermieten': 'zu vermieten', 'vermietet': 'vermietet', 'eigengenutzt': 'eigengenutzt'};
  String get statusAnzeige => statusText[status] ?? status;
}

/// Datum "28.11.2026".
String tagText(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String rolleText(String r) => switch (r) {
  'bewohner' => 'Bewohner',
  'eigentuemer' => 'Eigentümer',
  'ausschuss' => 'Ausschuss',
  'verwaltung' => 'Verwaltung',
  'technik' => 'Technik',
  'praesident' => 'Präsident',
  _ => r,
};

/// "28.11.2026, 18:30" (ohne Uhrzeit bei Mitternacht = ganztaegig).
String wannText(DateTime d) {
  final zeit = d.hour == 0 && d.minute == 0 ? '' : ', ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  return '${tagText(d)}$zeit';
}
