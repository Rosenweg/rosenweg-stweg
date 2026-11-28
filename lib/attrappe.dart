// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Antwortet wie die Haupt-API (Gemeinschaften, Mitteilungen, Kontakte, Wohnungen,
/// Einstellplaetze), mit erfundenen Daten – keine echten Personen oder Mitteilungen.
/// Fuer Tests, Bildschirmfotos und Entwicklung ohne Server (--dart-define=RW_ATTRAPPE=1).
class Attrappe implements Transport {
  Attrappe({
    this.gruppen = const ['r9-eigentuemer', 'stweg3-ausschuss', 'meg-eigentuemer'],
    this.mitteilungenRecht = 'write',
  });

  /// Gruppen der angemeldeten Person (nur fuer /api/auth/me).
  final List<String> gruppen;

  /// Seitenrecht `stweg-mitteilungen`: 'write', 'read' oder null.
  final String? mitteilungenRecht;

  final anfragen = <({String methode, String pfad, Object? koerper})>[];
  final erzwungen = <String, ApiAntwort>{};

  static const ich = 'erika.muster@example.org';

  late final _mitteilungen = <Map<String, dynamic>>[
    {
      'id': 3, 'stweg': 3, 'titel': 'Treppenhaus wird gestrichen', 'sichtbarkeit': 'bewohner', 'wichtig': true, 'angeheftet': true,
      'text': 'Vom **7. bis 11. Dezember** wird das Treppenhaus gestrichen.\n\n- Bitte Schuhe und Velos wegräumen\n- Der Lift ist am Montag gesperrt\n\nFragen an den Ausschuss.',
      'gueltig_bis': '2026-12-12', 'erstellt': '2026-11-25T09:00:00Z', 'geaendert': '2026-11-25T09:00:00Z', 'von': 'ausschuss@example.org', 'abgelaufen': false,
    },
    {
      'id': 2, 'stweg': 3, 'titel': 'Neue Hausordnung', 'sichtbarkeit': 'eigentuemer', 'wichtig': false, 'angeheftet': false,
      'text': 'Die Hausordnung wurde an der Versammlung angepasst. Sie liegt bei den Unterlagen.',
      'gueltig_bis': null, 'erstellt': '2026-11-10T09:00:00Z', 'geaendert': '2026-11-10T09:00:00Z', 'von': 'ausschuss@example.org', 'abgelaufen': false,
    },
    {
      'id': 1, 'stweg': 3, 'titel': 'Willkommen', 'sichtbarkeit': 'oeffentlich', 'wichtig': false, 'angeheftet': false,
      'text': 'Willkommen im Rosenweg 9. Hier steht, was die Hausgemeinschaft betrifft.',
      'gueltig_bis': null, 'erstellt': '2026-01-05T09:00:00Z', 'geaendert': '2026-01-05T09:00:00Z', 'von': null, 'abgelaufen': false,
    },
  ];

  final _plaetze = <Map<String, dynamic>>[
    {'id': 1, 'platz_nr': '1', 'typ': 'auto', 'status': 'vermietet', 'zugeordnet_name': 'Lea Probe', 'zugeordnet_email': 'lea.probe@example.org', 'notizen': null},
    {'id': 2, 'platz_nr': '2', 'typ': 'auto', 'status': 'zu_vermieten'},
    {'id': 3, 'platz_nr': '3', 'typ': 'motorrad', 'status': 'frei'},
  ];

  Map<String, dynamic> _gemeinschaft(int nr, String name, String adresse, List<String> rollen, {bool schreiben = false, bool plaetze = false}) => {
    'nr': nr, 'name': name, 'adresse': adresse, 'eigene': true, 'rollen': rollen,
    'darf': {'mitteilungen': schreiben, 'termine': schreiben, 'einstellplaetze': false},
    'einstellplaetze': plaetze, 'module': nr == 3 ? ['waschkueche'] : [], 'dokZugang': rollen.contains('bewohner') && rollen.length == 1 ? 'bewohner' : 'voll',
  };

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add((methode: methode, pfad: pfad, koerper: koerper));
    final z = erzwungen.remove('$methode $pfad');
    if (z != null) return z;
    final p = pfad.split('?').first;
    if (methode == 'GET' && p == '/api/auth/me') {
      return (status: 200, json: {
        'user': {
          'id': 7, 'username': 'erika.muster', 'name': 'Erika Muster', 'email': ich, 'role': 'user', 'groups': gruppen,
          'permissions': {'dashboard': 'read', 'stweg-mitteilungen': ?mitteilungenRecht},
        },
      });
    }
    if (methode == 'GET' && p == '/api/stweg/meine') {
      return (status: 200, json: {
        'stwegs': [
          _gemeinschaft(3, 'STWEG 3', 'Rosenweg 9', ['eigentuemer', 'ausschuss'], schreiben: mitteilungenRecht == 'write'),
          _gemeinschaft(8, 'MEG', 'Tiefeinstellhalle', ['eigentuemer'], plaetze: true),
        ],
        'kooperation': {'schreiben': false},
      });
    }
    final m = RegExp(r'^/api/stweg/(\d+)/mitteilungen(?:/(\d+))?$').firstMatch(p);
    if (m != null) {
      final nr = int.parse(m.group(1)!);
      if (methode == 'GET') {
        return (status: 200, json: {'stweg': nr, 'mitteilungen': nr == 3 ? (pfad.contains('wichtig=1') ? _mitteilungen.where((x) => x['wichtig'] == true).toList() : _mitteilungen) : []});
      }
      if (methode == 'POST' && koerper is Map) {
        final t = '${koerper['titel'] ?? ''}'.trim();
        if (t.isEmpty) return (status: 400, json: {'error': 'Titel fehlt', 'feld': 'titel'});
        _mitteilungen.insert(0, {...koerper.cast<String, dynamic>(), 'id': 10 + _mitteilungen.length, 'stweg': nr, 'erstellt': DateTime.now().toUtc().toIso8601String(), 'geaendert': DateTime.now().toUtc().toIso8601String(), 'abgelaufen': false});
        return (status: 201, json: _mitteilungen.first);
      }
      if (methode == 'PUT' && koerper is Map) {
        final i = _mitteilungen.indexWhere((x) => '${x['id']}' == m.group(2));
        if (i >= 0) _mitteilungen[i] = {..._mitteilungen[i], ...koerper.cast<String, dynamic>()};
        return (status: 200, json: i >= 0 ? _mitteilungen[i] : {});
      }
      if (methode == 'DELETE') {
        _mitteilungen.removeWhere((x) => '${x['id']}' == m.group(2));
        return (status: 200, json: {'ok': true});
      }
    }
    if (methode == 'GET' && RegExp(r'^/api/stweg/\d+/kontakte$').hasMatch(p)) {
      return (status: 200, json: {
        'stweg': 3,
        'ausschuss': [
          {'name': 'Erika Muster', 'email': ich, 'telefon': '+41 61 555 01 01', 'funktion': 'Vertreterin'},
        ],
        'wohnungen': [
          {'bezeichnung': '9.EG.1', 'typ': 'Wohnung', 'bewohner': [
            {'name': 'Max Beispiel', 'email': 'max.beispiel@example.org', 'telefon': '+41 61 555 01 02', 'rolle': 'eigentuemer'},
          ]},
          {'bezeichnung': '9.1OG.1', 'typ': 'Wohnung', 'bewohner': [
            {'name': 'Lea Probe', 'email': 'lea.probe@example.org', 'telefon': '+41 61 555 01 03', 'rolle': 'mieter'},
          ]},
        ],
      });
    }
    if (methode == 'GET' && p == '/api/verwaltungen/public') {
      return (status: 200, json: {'verwaltungen': [
        {'id': 1, 'stweg': 3, 'firma_name': 'Muster Verwaltungen AG', 'email': 'info@example.org', 'telefon': '061 555 02 02'},
      ]});
    }
    if (methode == 'GET' && p == '/api/verwaltungen/kontakte') {
      return (status: 200, json: {'kontakte': {'1': [
        {'name': 'Hans Beispiel', 'funktion': 'Bewirtschafter', 'email': 'hans.beispiel@example.org', 'telefon': '061 555 02 03'},
      ]}});
    }
    if (methode == 'GET' && RegExp(r'^/api/stweg/\d+/wohnungen$').hasMatch(p)) {
      return (status: 200, json: {'stweg': 3, 'wohnungen': [
        {'bezeichnung': '9.EG.1', 'stockwerk': 'EG', 'zimmer': '3.5', 'flaeche_m2': '92', 'bewohnt_von': 'eigentuemer', 'wertquote_zaehler': 120, 'wertquote_nenner': 1000},
        {'bezeichnung': '9.1OG.1', 'stockwerk': '1. OG', 'zimmer': '4.5', 'flaeche_m2': '110', 'bewohnt_von': 'mieter', 'besonderheiten': 'Balkon', 'wertquote_zaehler': 150, 'wertquote_nenner': 1000},
      ]});
    }
    if (methode == 'GET' && p == '/api/meg/einstellplaetze') return (status: 200, json: _plaetze);
    if (methode == 'GET' && p == '/api/termine') {
      return (status: 200, json: {'termine': [
        {'title': 'Eigentümerversammlung', 'start': DateTime.now().add(const Duration(days: 12)).toUtc().toIso8601String()},
        {'title': 'Lift-Wartung', 'start': DateTime.now().add(const Duration(days: 20)).toUtc().toIso8601String()},
      ]});
    }
    if (methode == 'GET' && p == '/api/public/ausschuss') {
      return (status: 200, json: {
        'vertreter': [{'stweg_nummer': 3, 'email': 'stweg3@example.org', 'vertreter': [{'name': 'Erika Muster'}]}],
        'praesident': {'name': 'Paul Probe', 'email': 'praesident@example.org'},
      });
    }
    if (methode == 'GET' && p == '/api/public/technik') {
      return (status: 200, json: {'mitglieder': [{'name': 'Tina Technik'}]});
    }
    return (status: 404, json: {'error': 'Nicht gefunden: $methode $pfad'});
  }
}
