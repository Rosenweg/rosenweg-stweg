// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../stweg_api.dart';
import '../verweise.dart';
import 'haupt.dart';

/// Hausverwaltung, Ausschuss und Kontaktliste nach Wohnung, mit Suche. Anrufen und
/// Schreiben macht die Telefon- bzw. Mail-App. Kein Offline-Speicher: die Liste
/// steht nur im Arbeitsspeicher und verschwindet mit der Seite (geteilte Telefone).
/// Auf geteilten Telefonen liefert die API nur interne Nummern.
class KontakteSeite extends StatefulWidget {
  const KontakteSeite({super.key, required this.sitzung, required this.api, required this.ort, required this.umschalter});
  final RosenwegSitzung sitzung;
  final StwegApi api;
  final Ort ort;
  final Widget umschalter;

  @override
  State<KontakteSeite> createState() => _KontakteSeiteState();
}

class _KontakteSeiteState extends State<KontakteSeite> {
  List<Kontakt> _verwaltung = const [];
  List<Kontakt> _ausschuss = const [];
  List<WohnungKontakte> _wohnungen = const [];
  ({List<Kontakt> gesamtausschuss, Kontakt? praesident, List<Kontakt> technik})? _koop;
  bool _geladen = false;
  Object? _fehler;
  String _suche = '';

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void didUpdateWidget(covariant KontakteSeite old) {
    super.didUpdateWidget(old);
    if (old.ort.nr != widget.ort.nr) {
      _zuruecksetzen();
      _laden();
    }
  }

  void _zuruecksetzen() {
    _verwaltung = const [];
    _ausschuss = const [];
    _wohnungen = const [];
    _koop = null;
    _geladen = false;
  }

  Future<void> _laden() async {
    setState(() {
      _fehler = null;
      _geladen = false;
    });
    try {
      if (widget.ort.kooperation) {
        _koop = await widget.api.kooperation();
      } else {
        final nr = widget.ort.nr;
        try {
          _verwaltung = await widget.api.verwaltung(nr);
        } catch (e) {
          Protokoll.schreiben('Verwaltung', e);
        }
        final k = await widget.api.kontakte(nr);
        _ausschuss = k.ausschuss;
        _wohnungen = k.wohnungen;
      }
      if (mounted) setState(() => _geladen = true);
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  bool _passt(Kontakt k) => _suche.isEmpty || '${k.name} ${k.email ?? ''} ${k.telefon ?? ''} ${k.funktion ?? ''}'.toLowerCase().contains(_suche);

  Future<void> _pdf() async {
    final nr = widget.ort.nr;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PdfAnzeige(titel: 'Kontaktliste ${widget.ort.name}', laden: () => widget.api.pdf('/api/stweg/$nr/kontakte.pdf', 'kontaktliste-stweg$nr.pdf'))));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (_fehler != null) return FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden);
    final kartenListe = <Widget>[];
    if (_geladen) {
      final koop = _koop;
      if (koop != null) {
        kartenListe.addAll([
          _Gruppe('Präsident', [if (koop.praesident != null) koop.praesident!].where(_passt).toList()),
          _Gruppe('Gesamtausschuss', koop.gesamtausschuss.where(_passt).toList()),
          _Gruppe('Technik', koop.technik.where(_passt).toList()),
        ]);
      } else {
        kartenListe.addAll([
          _Gruppe('Hausverwaltung', _verwaltung.where(_passt).toList(), leer: 'Keine Hausverwaltung eingetragen – der Ausschuss übernimmt.'),
          _Gruppe('Ausschuss', _ausschuss.where(_passt).toList()),
          for (final w in _wohnungen)
            if (w.kontakte.any(_passt)) _Gruppe(w.bezeichnung, w.kontakte.where(_passt).toList()),
        ]);
      }
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        widget.umschalter,
        Row(
          children: [
            Expanded(child: Text('Kontakte · ${widget.ort.name}', style: t.titleLarge)),
            if (!widget.ort.kooperation && !widget.sitzung.geteiltesTelefon)
              TextButton.icon(onPressed: _pdf, icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('PDF')),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name, Wohnung, Nummer suchen', border: OutlineInputBorder(), isDense: true),
          onChanged: (v) => setState(() => _suche = v.trim().toLowerCase()),
        ),
        const SizedBox(height: 12),
        if (!_geladen) const Padding(padding: EdgeInsets.all(32), child: LadeAnzeige()) else ...kartenListe,
        if (_geladen && widget.ort.kooperation)
          const Hinweis('Nur Namen: Kontakt läuft über die Sammeladressen praesident@, technik@ und stwegN@rosenweg4303.ch.'),
        if (_geladen && !widget.ort.kooperation)
          const Hinweis('Vertraulich: Die Kontaktliste ist nur für die Bewohner und Eigentümer dieser STWEG bestimmt.'),
      ],
    );
  }
}

class _Gruppe extends StatelessWidget {
  const _Gruppe(this.titel, this.kontakte, {this.leer});
  final String titel;
  final List<Kontakt> kontakte;
  final String? leer;

  @override
  Widget build(BuildContext context) {
    if (kontakte.isEmpty && leer == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Abschnitt(
        titel: titel,
        kind: kontakte.isEmpty
            ? Text(leer!)
            : Column(children: [for (final k in kontakte) _KontaktZeile(k)]),
      ),
    );
  }
}

class _KontaktZeile extends StatelessWidget {
  const _KontaktZeile(this.k);
  final Kontakt k;

  @override
  Widget build(BuildContext context) {
    final rolle = [if (k.funktion != null) k.funktion!, if (k.rolle != null) rolleText(k.rolle!)].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(k.name),
      subtitle: Text([if (rolle.isNotEmpty) rolle, if (k.telefon != null) k.telefon!, if (k.email != null) k.email!].join('\n')),
      isThreeLine: rolle.isNotEmpty && (k.telefon != null || k.email != null),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (k.telefon != null) IconButton(tooltip: 'Anrufen', onPressed: () => kontaktOeffnen(context, 'tel', k.telefon!.replaceAll(' ', '')), icon: const Icon(Icons.call_outlined)),
          if (k.email != null) IconButton(tooltip: 'Schreiben', onPressed: () => kontaktOeffnen(context, 'mailto', k.email!), icon: const Icon(Icons.mail_outline)),
        ],
      ),
    );
  }
}

/// PDF nur anzeigen: kein Speichern, kein Teilen (vertraulich). Der Server setzt den Vermerk.
class _PdfAnzeige extends StatelessWidget {
  const _PdfAnzeige({required this.titel, required this.laden});
  final String titel;
  final Future<DateiDaten> Function() laden;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(titel)), body: PdfAnsicht(laden: laden));
}

/// Fuer Haus.dart: dieselbe Anzeige.
Widget pdfAnzeige(String titel, Future<DateiDaten> Function() laden) => _PdfAnzeige(titel: titel, laden: laden);
