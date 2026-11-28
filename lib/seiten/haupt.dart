// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../abfrage.dart';
import '../daten.dart';
import '../stweg_api.dart';
import 'einstellungen.dart';
import 'haus.dart';
import 'kontakte.dart';
import 'uebersicht.dart';

/// Die App nach der Anmeldung: "Meine Gemeinschaft".
///
///  * Oben der Umschalter (nur wenn es mehrere gibt): eigene STWEGs zuerst, die
///    MEG, die Kooperation; Technik/Praesident sehen alle. Die letzte Wahl
///    bleibt gemerkt.
///  * Uebersicht: Mitteilungen (angeheftet zuerst), naechste Termine, Spruenge in
///    Termine, Unterlagen, Projekte, Reparatur, Waschkueche, ZEV, Energie.
///  * Kontakte: Hausverwaltung, Ausschuss, Kontaktliste mit Suche, PDF.
///  * Haus: Wohnungen, bei der MEG die Einstellplaetze.
///
/// Die Farbe (rot, blau, gruen) gilt fuer die ganze App und richtet sich nach der
/// hoechsten Rolle der Person (`farbRechte: stweg-mitteilungen`).
class Haupt extends StatefulWidget {
  const Haupt({super.key, required this.sitzung, this.speicher, this.hintergrund});
  final RosenwegSitzung sitzung;
  final AppSpeicher? speicher;

  /// Abfrage im Hintergrund beim System anmelden (main.dart); null = nicht.
  final Future<void> Function()? hintergrund;

  @override
  State<Haupt> createState() => _HauptState();
}

class _HauptState extends State<Haupt> {
  late final StwegApi _api = StwegApi(widget.sitzung);
  List<Gemeinschaft>? _liste;
  bool _kooperationSchreiben = false;
  Object? _fehler;
  int _auswahl = 0; // Nummer; 0 = Kooperation
  int _runde = 0;
  String? _oeffneMitteilung;
  final _abos = <StreamSubscription<Object>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.sitzung.rechte.laden().ignore();
      _laden();
      _benachrichtigungen();
    });
  }

  Future<AppSpeicher> _sp() async => widget.speicher ?? await AppSpeicher.app();

  Future<void> _laden() async {
    setState(() {
      _fehler = null;
    });
    try {
      final r = await _api.meine();
      final gemerkt = await (await _sp()).lesen('auswahl');
      final nummern = {for (final g in r.stwegs) g.nr, kooperationNr};
      var auswahl = gemerkt is num && nummern.contains(gemerkt.toInt()) ? gemerkt.toInt() : (r.stwegs.where((g) => g.eigene).firstOrNull ?? r.stwegs.firstOrNull)?.nr ?? kooperationNr;
      if (!mounted) return;
      setState(() {
        _liste = r.stwegs;
        _kooperationSchreiben = r.kooperationSchreiben;
        _auswahl = auswahl;
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  Future<void> _waehlen(int nr) async {
    setState(() => _auswahl = nr);
    await (await _sp()).schreiben('auswahl', nr);
  }

  /// Benachrichtigungen einrichten und die Abfrage im Hintergrund anmelden.
  /// Gefragt wird erst, wenn die Person es in den Einstellungen einschaltet.
  Future<void> _benachrichtigungen() async {
    try {
      await Benachrichtigung.einrichten(widget.sitzung.app);
      _abos.add(Benachrichtigung.angetippt.listen(_ziel));
      final z = await Benachrichtigung.startZiel();
      if (z != null) _ziel(z);
      await widget.hintergrund?.call();
    } catch (e) {
      Protokoll.schreiben('Benachrichtigungen', e);
    }
  }

  /// Ziel einer Benachrichtigung: `mitteilung/3/41` – die Gemeinschaft zeigen.
  @visibleForTesting
  void oeffneZiel(String ziel) => _ziel(ziel);

  void _ziel(String ziel) {
    final t = ziel.split('/');
    if (t.length >= 2 && t.first == 'mitteilung') {
      final nr = int.tryParse(t[1]);
      if (nr != null && mounted) {
        setState(() {
          _auswahl = nr;
          _runde++;
          _oeffneMitteilung = t.length > 2 ? t[2] : null;
        });
      }
    }
  }

  /// Am Computer fragt die laufende App selbst (kein System-Hintergrund).
  Future<void> _nachfragen() async {
    if (!HintergrundAbfrage.vomSystem && !widget.sitzung.geteiltesTelefon) {
      await HintergrundAbfrage.einmal(widget.sitzung.app, stwegAbfrage, sitzung: widget.sitzung);
    }
  }

  @override
  void dispose() {
    for (final a in _abos) {
      a.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sitzung;
    final liste = _liste;
    Widget inhalt;
    if (_fehler != null) {
      inhalt = FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden);
    } else if (liste == null) {
      inhalt = const LadeAnzeige();
    } else {
      final g = liste.where((x) => x.nr == _auswahl).firstOrNull;
      final koop = _auswahl == kooperationNr;
      final ort = Ort(
        nr: _auswahl,
        gemeinschaft: g,
        kooperation: koop,
        schreiben: koop ? _kooperationSchreiben : (g?.schreiben ?? false),
      );
      final umschalter = Umschalter(liste: liste, auswahl: _auswahl, gewaehlt: _waehlen);
      inhalt = BeimOeffnen(
        pruefen: _nachfragen,
        alle: const Duration(minutes: 5),
        child: RosenwegGeruest(
          key: ValueKey(_runde), // nur eine Benachrichtigung baut neu; der Umschalter behält den Reiter
          titel: Text(s.app.name),
          logo: Padding(padding: const EdgeInsets.all(10), child: FarbLogo(sitzung: s, klein: true)),
          aktionen: [_Menue(sitzung: s, liste: liste, api: _api)],
          ziele: [
            GeruestZiel(
              titel: 'Übersicht',
              symbol: Icons.home_outlined,
              gewaehltSymbol: Icons.home,
              seite: (_) => UebersichtSeite(sitzung: s, api: _api, ort: ort, umschalter: umschalter, oeffneMitteilung: _oeffneMitteilung),
            ),
            GeruestZiel(
              titel: 'Kontakte',
              symbol: Icons.contacts_outlined,
              gewaehltSymbol: Icons.contacts,
              seite: (_) => KontakteSeite(sitzung: s, api: _api, ort: ort, umschalter: umschalter),
            ),
            GeruestZiel(
              titel: 'Haus',
              symbol: Icons.apartment_outlined,
              gewaehltSymbol: Icons.apartment,
              seite: (_) => HausSeite(sitzung: s, api: _api, ort: ort, umschalter: umschalter),
            ),
          ],
        ),
      );
    }
    return inhalt;
  }
}

/// Die gewaehlte Gemeinschaft (oder die Kooperation) mit dem, was die Person dort darf.
class Ort {
  const Ort({required this.nr, this.gemeinschaft, this.kooperation = false, this.schreiben = false});
  final int nr;
  final Gemeinschaft? gemeinschaft;
  final bool kooperation;
  final bool schreiben;
  String get name => kooperation ? 'Kooperation' : (gemeinschaft?.name ?? 'STWEG $nr');
}

/// Chips oben auf jeder Seite; mit nur einer Gemeinschaft und ohne Kooperation-Wahl
/// trotzdem sichtbar (die Kooperation gibt es fuer alle).
class Umschalter extends StatelessWidget {
  const Umschalter({super.key, required this.liste, required this.auswahl, required this.gewaehlt});
  final List<Gemeinschaft> liste;
  final int auswahl;
  final ValueChanged<int> gewaehlt;

  @override
  Widget build(BuildContext context) {
    final eigene = liste.where((g) => g.eigene).toList();
    final weitere = liste.where((g) => !g.eigene).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final g in eigene) ChoiceChip(label: Text(g.name), selected: auswahl == g.nr, onSelected: (_) => gewaehlt(g.nr)),
          ChoiceChip(avatar: const Icon(Icons.handshake_outlined, size: 18), label: const Text('Kooperation'), selected: auswahl == kooperationNr, onSelected: (_) => gewaehlt(kooperationNr)),
          if (weitere.isNotEmpty)
            PopupMenuButton<int>(
              tooltip: 'Weitere Gemeinschaften',
              onSelected: gewaehlt,
              itemBuilder: (_) => [for (final g in weitere) PopupMenuItem(value: g.nr, child: Text(g.name))],
              child: Chip(
                label: Text(weitere.any((g) => g.nr == auswahl) ? weitere.firstWhere((g) => g.nr == auswahl).name : 'Weitere'),
                avatar: const Icon(Icons.expand_more, size: 18),
                backgroundColor: weitere.any((g) => g.nr == auswahl) ? Theme.of(context).colorScheme.secondaryContainer : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Menue oben rechts: Anmeldung, Benachrichtigungen, Ueber, Abmelden (nicht auf
/// geteilten Telefonen – dort meldet Rosenweg Geraet ab).
class _Menue extends StatelessWidget {
  const _Menue({required this.sitzung, required this.liste, required this.api});
  final RosenwegSitzung sitzung;
  final List<Gemeinschaft> liste;
  final StwegApi api;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Mehr',
    onSelected: (w) async {
      switch (w) {
        case 'anmeldung':
          await zeigeAnmeldung(context, sitzung);
        case 'benachrichtigungen':
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EinstellungenSeite(sitzung: sitzung, liste: liste)));
        case 'ueber':
          await zeigeUeber(context, sitzung.app);
        case 'abmelden':
          if (await frage(context, 'Abmelden?', 'Danach musst du dich neu anmelden.', ja: 'Abmelden')) {
            await HintergrundAbfrage.abmelden(sitzung.app);
            await sitzung.abmelden();
          }
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(value: 'anmeldung', child: Text('Anmeldung: ${sitzung.name ?? 'angemeldet'}')),
      if (!sitzung.geteiltesTelefon) const PopupMenuItem(value: 'benachrichtigungen', child: Text('Benachrichtigungen')),
      PopupMenuItem(value: 'ueber', child: Text('Über ${sitzung.app.name}')),
      if (!sitzung.geteiltesTelefon) const PopupMenuItem(value: 'abmelden', child: Text('Abmelden')),
    ],
  );
}
