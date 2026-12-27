// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../stweg_api.dart';
import '../verweise.dart';
import 'haupt.dart';
import 'mitteilungen.dart';

/// Startseite: Mitteilungen der Gemeinschaft (angeheftet zuerst), die naechsten
/// Termine als Vorschau und Spruenge in die anderen Funktionen. Termine,
/// Unterlagen, Projekte usw. werden nicht nachgebaut, nur verlinkt.
class UebersichtSeite extends StatefulWidget {
  const UebersichtSeite({super.key, required this.sitzung, required this.api, required this.ort, required this.umschalter, this.oeffneMitteilung});
  final RosenwegSitzung sitzung;
  final StwegApi api;
  final Ort ort;
  final Widget umschalter;

  /// Aus einer Benachrichtigung: diese Mitteilung nach oben.
  final String? oeffneMitteilung;

  @override
  State<UebersichtSeite> createState() => _UebersichtSeiteState();
}

class _UebersichtSeiteState extends State<UebersichtSeite> {
  List<Mitteilung>? _mitteilungen;
  List<({String titel, DateTime? beginn})> _termine = const [];
  Object? _fehler;
  bool _alle = false;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void didUpdateWidget(covariant UebersichtSeite old) {
    super.didUpdateWidget(old);
    if (old.ort.nr != widget.ort.nr) {
      _zuruecksetzen();
      _laden();
    }
  }

  void _zuruecksetzen() {
    _mitteilungen = null;
    _termine = const [];
    _alle = false;
  }

  Future<void> _laden() async {
    setState(() => _fehler = null);
    try {
      final m = await widget.api.mitteilungen(widget.ort.nr, alle: _alle && widget.ort.schreiben);
      if (mounted) setState(() => _mitteilungen = m);
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
      return;
    }
    if (!widget.ort.kooperation) {
      try {
        final t = await widget.api.termine(widget.ort.nr);
        if (mounted) setState(() => _termine = t);
      } catch (e) {
        Protokoll.schreiben('Termine-Vorschau', e); // nur eine Vorschau: still
      }
    }
  }

  Future<void> _schreiben([Mitteilung? alt]) async {
    final g = widget.ort.gemeinschaft;
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => MitteilungFormular(
        api: widget.api,
        g: g ?? const Gemeinschaft(nr: kooperationNr, name: 'Kooperation'),
        alt: alt,
        kooperation: widget.ort.kooperation,
        mitBild: !widget.sitzung.geteiltesTelefon,
      ),
    ));
    if (ok == true) await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ort = widget.ort;
    final g = ort.gemeinschaft;
    final liste = _mitteilungen;
    final oben = widget.oeffneMitteilung;
    final sortiert = liste == null
        ? null
        : [
            ...liste.where((m) => '${m.id}' == oben),
            ...liste.where((m) => '${m.id}' != oben),
          ];
    return Scaffold(
      floatingActionButton: ort.schreiben
          ? FloatingActionButton.extended(onPressed: () => _schreiben(), icon: const Icon(Icons.edit), label: const Text('Mitteilung'))
          : null,
      body: _fehler != null
          ? FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden)
          : RefreshIndicator(
              onRefresh: _laden,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  widget.umschalter,
                  Text(ort.name, style: t.headlineSmall),
                  if (g != null && g.adresse.isNotEmpty) Text(g.adresse, style: t.bodyMedium),
                  if (g != null && g.rollen.isNotEmpty)
                    Text('Sie sind: ${g.rollen.map(rolleText).join(', ')}', style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  if (sortiert == null)
                    const Padding(padding: EdgeInsets.all(32), child: LadeAnzeige())
                  else if (sortiert.isEmpty)
                    const Hinweis('Keine Mitteilungen.')
                  else
                    for (final m in sortiert)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: MitteilungKarte(m: m, api: widget.api, bearbeiten: ort.schreiben ? () => _schreiben(m) : null),
                      ),
                  if (ort.schreiben)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Auch abgelaufene zeigen'),
                      value: _alle,
                      onChanged: (v) {
                        setState(() => _alle = v);
                        _laden();
                      },
                    ),
                  if (_termine.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Abschnitt(
                      titel: 'Nächste Termine',
                      symbol: Icons.event_outlined,
                      kind: Column(
                        children: [
                          for (final x in _termine)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(x.titel),
                              subtitle: x.beginn == null ? null : Text(wannText(x.beginn!)),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (g != null) ...[
                    const SizedBox(height: 8),
                    Abschnitt(
                      titel: 'Weiter zu',
                      symbol: Icons.open_in_new,
                      erklaerung: 'Öffnet die Rosenweg-App dafür, sonst die Web-Seite.',
                      kind: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in sprungeFuer(g))
                            ActionChip(avatar: Icon(s.symbol, size: 18), label: Text(s.titel), tooltip: s.hinweis, onPressed: () => sprungOeffnen(context, s.url)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
