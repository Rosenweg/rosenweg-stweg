// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../stweg_api.dart';
import 'haupt.dart';
import 'kontakte.dart' show pdfAnzeige;

/// Wohnungen der STWEG (Belegung nur fuer Mitglieder), bei der MEG zusaetzlich
/// die Einstellplaetze (Verwalter der MEG aendern sie).
class HausSeite extends StatefulWidget {
  const HausSeite({super.key, required this.sitzung, required this.api, required this.ort, required this.umschalter});
  final RosenwegSitzung sitzung;
  final StwegApi api;
  final Ort ort;
  final Widget umschalter;

  @override
  State<HausSeite> createState() => _HausSeiteState();
}

class _HausSeiteState extends State<HausSeite> {
  List<Wohnung>? _wohnungen;
  List<Einstellplatz>? _plaetze;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void didUpdateWidget(covariant HausSeite old) {
    super.didUpdateWidget(old);
    if (old.ort.nr != widget.ort.nr) {
      _zuruecksetzen();
      _laden();
    }
  }

  void _zuruecksetzen() {
    _wohnungen = null;
    _plaetze = null;
  }

  Future<void> _laden() async {
    final g = widget.ort.gemeinschaft;
    if (g == null) return;
    setState(() => _fehler = null);
    try {
      _wohnungen = await widget.api.wohnungen(g.nr);
      if (g.einstellplaetze) _plaetze = await widget.api.einstellplaetze();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  void _pdf(String titel, String pfad, String name) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pdfAnzeige(titel, () => widget.api.pdf(pfad, name))));
  }

  Future<void> _platz(Einstellplatz p) async {
    final status = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('Platz ${p.nr}'),
        children: [for (final s in Einstellplatz.statusText.entries) SimpleDialogOption(onPressed: () => Navigator.pop(c, s.key), child: Text(s.value))],
      ),
    );
    if (status == null || status == p.status) return;
    try {
      await widget.api.platzAendern(p.id, {'status': status});
      await _laden();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    final g = widget.ort.gemeinschaft;
    if (g == null) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        widget.umschalter,
        const Hinweis('Die Kooperation hat keine Wohnungen. Wählen Sie oben eine STWEG oder die MEG.'),
      ]);
    }
    if (_fehler != null) return FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden);
    final pdfOk = !widget.sitzung.geteiltesTelefon;
    return RefreshIndicator(
      onRefresh: _laden,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          widget.umschalter,
          Row(
            children: [
              Expanded(child: Text('${g.name} · ${g.adresse}', style: t.titleLarge)),
              if (pdfOk && (_wohnungen?.isNotEmpty ?? false))
                TextButton.icon(
                  onPressed: () => _pdf('Wohnungsliste ${g.name}', '/api/stweg/${g.nr}/wohnungen.pdf', 'wohnungsliste.pdf'),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('PDF'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (g.einstellplaetze) ...[
            Abschnitt(
              titel: 'Einstellplätze',
              symbol: Icons.local_parking,
              erklaerung: g.einstellplaetzeVerwalten ? 'Antippen = Stand ändern.' : 'Platz, Typ und Stand; Ihr eigener Platz mit Namen.',
              aktion: pdfOk && g.einstellplaetzeVerwalten
                  ? TextButton(onPressed: () => _pdf('Einstellplätze MEG', '/api/meg/einstellplaetze.pdf', 'einstellplaetze.pdf'), child: const Text('PDF'))
                  : null,
              kind: _plaetze == null
                  ? const LadeAnzeige()
                  : Column(
                      children: [
                        Text('${_plaetze!.where((p) => p.status == 'zu_vermieten' || p.status == 'frei').length} von ${_plaetze!.length} Plätzen frei oder zu vermieten'),
                        for (final p in _plaetze!)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: Icon(p.typ == 'motorrad' ? Icons.two_wheeler : Icons.directions_car_outlined, color: f.onSurfaceVariant),
                            title: Text('Platz ${p.nr}'),
                            subtitle: Text([p.statusAnzeige, if (p.name != null) p.name!].join(' · ')),
                            onTap: g.einstellplaetzeVerwalten ? () => _platz(p) : null,
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
          ],
          Abschnitt(
            titel: 'Wohnungen',
            symbol: Icons.apartment_outlined,
            kind: _wohnungen == null
                ? const LadeAnzeige()
                : _wohnungen!.isEmpty
                    ? const Text('Keine Wohnungen sichtbar.')
                    : Column(
                        children: [
                          for (final w in _wohnungen!)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(w.bezeichnung),
                              subtitle: Text([
                                if (w.zimmer != null) '${w.zimmer} Zi.',
                                if (w.flaeche != null) '${w.flaeche} m²',
                                if (w.wertquote != null) 'Wertquote ${w.wertquote}',
                                if (w.bewohntVon != null) w.bewohntVon!,
                                if (w.besonderheiten != null) w.besonderheiten!,
                              ].join(' · ')),
                            ),
                        ],
                      ),
          ),
          const SizedBox(height: 8),
          const Hinweis('Vertraulich: Belegung und Wertquote sind nur für Mitglieder dieser STWEG sichtbar.'),
        ],
      ),
    );
  }
}
