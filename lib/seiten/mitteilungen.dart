// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../stweg_api.dart';
import '../verweise.dart';

/// Markdown der Mitteilung. Bilder (`bild:<id>`) laedt die App mit der Anmeldung;
/// auf geteilten Telefonen gehen Dateien noch nicht – dort steht ein Satz statt des Bildes.
class MitteilungText extends StatelessWidget {
  const MitteilungText({super.key, required this.text, required this.api});
  final String text;
  final StwegApi api;

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: text,
    softLineBreak: true,
    onTapLink: (_, href, _) {
      final u = href == null ? null : Uri.tryParse(href);
      if (u != null && (u.scheme == 'http' || u.scheme == 'https' || u.scheme == 'mailto' || u.scheme == 'tel')) sprungOeffnen(context, u);
    },
    imageBuilder: (u, titel, alt) {
      if (u.scheme == 'bild') {
        final id = u.path.isNotEmpty ? u.path : u.host;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: GeladenesBild(laden: () => api.bild(id), titel: alt ?? 'Bild', hoehe: 220),
        );
      }
      return const SizedBox.shrink(); // fremde Bildadressen laedt die App nie
    },
  );
}

/// Eine Mitteilung als Karte: Titel, Schilder, Text; Schreibende bekommen "Bearbeiten".
class MitteilungKarte extends StatelessWidget {
  const MitteilungKarte({super.key, required this.m, required this.api, this.bearbeiten, this.neu = false});
  final Mitteilung m;
  final StwegApi api;
  final VoidCallback? bearbeiten;
  final bool neu;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    final datum = m.erstellt == null ? '' : tagText(m.erstellt!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (m.angeheftet) ...[Icon(Icons.push_pin, size: 18, color: f.primary), const SizedBox(width: 6)],
                Expanded(child: Text(m.titel, style: t.titleMedium)),
                if (bearbeiten != null)
                  IconButton(tooltip: 'Bearbeiten', onPressed: bearbeiten, icon: const Icon(Icons.edit_outlined)),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (datum.isNotEmpty) Text(datum, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant)),
                if (m.wichtig) _Schild('Wichtig', f.error),
                if (m.sichtbarkeit != Sichtbarkeit.bewohner) _Schild(m.sichtbarkeit.kurz, m.sichtbarkeit == Sichtbarkeit.oeffentlich ? f.error : f.tertiary),
                if (m.abgelaufen) _Schild('Abgelaufen', f.outline),
                if (m.gueltigBis != null && !m.abgelaufen) Text('bis ${_bisText(m.gueltigBis!)}', style: t.bodySmall?.copyWith(color: f.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 8),
            MitteilungText(text: m.text, api: api),
          ],
        ),
      ),
    );
  }
}

class _Schild extends StatelessWidget {
  const _Schild(this.text, this.farbe);
  final String text;
  final Color farbe;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: farbe.withValues(alpha: 0.1),
      border: Border.all(color: farbe.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: TextStyle(color: farbe, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}

/// Mitteilung schreiben oder aendern: Titel, Text in Markdown mit Knoepfen und
/// Vorschau, Bild, Sichtbarkeit (Vorgabe Bewohner; "oeffentlich" warnt deutlich),
/// "wichtig" (Benachrichtigung), "oben anheften", "gueltig bis". Liefert true, wenn gespeichert.
class MitteilungFormular extends StatefulWidget {
  const MitteilungFormular({super.key, required this.api, required this.g, this.alt, this.kooperation = false, this.mitBild = true});
  final StwegApi api;
  final Gemeinschaft g;
  final Mitteilung? alt;
  final bool kooperation;

  /// false auf geteilten Telefonen: Dateien gehen dort noch nicht.
  final bool mitBild;

  @override
  State<MitteilungFormular> createState() => _MitteilungFormularState();
}

class _MitteilungFormularState extends State<MitteilungFormular> {
  late final _titel = TextEditingController(text: widget.alt?.titel);
  late final _text = TextEditingController(text: widget.alt?.text);
  late Sichtbarkeit _sicht = widget.alt?.sichtbarkeit ?? Sichtbarkeit.bewohner;
  late bool _wichtig = widget.alt?.wichtig ?? false;
  late bool _angeheftet = widget.alt?.angeheftet ?? false;
  late String? _bis = widget.alt?.gueltigBis;
  bool _vorschau = false;
  bool _laeuft = false;
  String? _fehlerTitel;
  String? _fehlerText;

  int get _nr => widget.kooperation ? kooperationNr : widget.g.nr;

  @override
  void dispose() {
    _titel.dispose();
    _text.dispose();
    super.dispose();
  }

  /// Markdown um die Auswahl legen bzw. am Zeilenanfang einfuegen.
  void _umgeben(String vor, [String nach = '']) {
    final s = _text.selection;
    final t = _text.text;
    final a = s.isValid ? s.start : t.length;
    final e = s.isValid ? s.end : t.length;
    final mitte = t.substring(a, e);
    _text.value = TextEditingValue(
      text: t.replaceRange(a, e, '$vor$mitte$nach'),
      selection: TextSelection.collapsed(offset: a + vor.length + mitte.length + (mitte.isEmpty ? 0 : nach.length)),
    );
  }

  Future<void> _bild(DateiDaten? d) async {
    if (d == null) return;
    setState(() => _laeuft = true);
    try {
      final md = await widget.api.bildHochladen(_nr, d);
      if (md.isNotEmpty) {
        final t = _text.text;
        _text.text = '${t.trimRight()}${t.trim().isEmpty ? '' : '\n\n'}$md\n';
      }
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _datum() async {
    final jetzt = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_bis ?? '') ?? jetzt.add(const Duration(days: 14)),
      firstDate: jetzt,
      lastDate: jetzt.add(const Duration(days: 730)),
      helpText: 'Gültig bis',
    );
    if (d != null) setState(() => _bis = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
  }

  Future<void> _speichern() async {
    final ti = _titel.text.trim(), te = _text.text.trim();
    setState(() {
      _fehlerTitel = ti.isEmpty ? 'Bitte einen Titel eingeben.' : null;
      _fehlerText = te.isEmpty ? 'Bitte einen Text eingeben.' : null;
    });
    if (ti.isEmpty || te.isEmpty) return;
    if (_sicht == Sichtbarkeit.oeffentlich) {
      final ok = await frage(
        context,
        'Öffentlich veröffentlichen?',
        'Diese Mitteilung kann jede Person im Internet lesen, auch ohne Anmeldung – samt Bildern. '
            'Keine Namen, Schäden oder Fotos aus Wohnungen veröffentlichen.',
        ja: 'Öffentlich speichern',
        gefaehrlich: true,
      );
      if (!ok) return;
    }
    setState(() => _laeuft = true);
    try {
      await widget.api.speichern(_nr, id: widget.alt?.id, felder: {
        'titel': ti,
        'text': te,
        'sichtbarkeit': _sicht.wert,
        'wichtig': _wichtig,
        'angeheftet': _angeheftet,
        'gueltig_bis': _bis,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _laeuft = false);
        zeigeMeldung(context, fehlerText(e), fehler: true);
      }
    }
  }

  Future<void> _loeschen() async {
    final a = widget.alt;
    if (a == null) return;
    if (!await frage(context, 'Mitteilung löschen?', 'Sie verschwindet für alle. Der Verlauf bleibt bei der Verwaltung erhalten.', ja: 'Löschen', gefaehrlich: true)) return;
    try {
      await widget.api.loeschen(_nr, a.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = Theme.of(context).colorScheme;
    final ort = widget.kooperation ? 'Kooperation' : widget.g.name;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.alt == null ? 'Neue Mitteilung · $ort' : 'Mitteilung ändern'),
        actions: [
          if (widget.alt != null) IconButton(tooltip: 'Löschen', onPressed: _laeuft ? null : _loeschen, icon: const Icon(Icons.delete_outline)),
          TextButton(onPressed: _laeuft ? null : _speichern, child: const Text('Speichern')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titel,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: 'Titel', errorText: _fehlerTitel, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 4,
            children: [
              IconButton(tooltip: 'Fett', onPressed: () => _umgeben('**', '**'), icon: const Icon(Icons.format_bold)),
              IconButton(tooltip: 'Kursiv', onPressed: () => _umgeben('*', '*'), icon: const Icon(Icons.format_italic)),
              IconButton(tooltip: 'Überschrift', onPressed: () => _umgeben('## '), icon: const Icon(Icons.title)),
              IconButton(tooltip: 'Liste', onPressed: () => _umgeben('- '), icon: const Icon(Icons.format_list_bulleted)),
              IconButton(tooltip: 'Link', onPressed: () => _umgeben('[', '](https://)'), icon: const Icon(Icons.link)),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('Schreiben')), ButtonSegment(value: true, label: Text('Vorschau'))],
                selected: {_vorschau},
                onSelectionChanged: (s) => setState(() => _vorschau = s.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_vorschau)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _text.text.trim().isEmpty ? const Text('Noch kein Text.') : MitteilungText(text: _text.text, api: widget.api),
              ),
            )
          else
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: 20,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                labelText: 'Text',
                alignLabelWithHint: true,
                helperText: 'Markdown: **fett**, *kursiv*, ## Überschrift, - Liste',
                errorText: _fehlerText,
                border: const OutlineInputBorder(),
              ),
            ),
          const SizedBox(height: 8),
          if (widget.mitBild)
            FotoFeld(titel: 'Bild einfügen', geaendert: _bild, hinweis: 'Das Bild wird verkleinert hochgeladen und unten an den Text gehängt.'),
          const SizedBox(height: 16),
          Text('Wer darf sie lesen?', style: Theme.of(context).textTheme.titleSmall),
          RadioGroup<Sichtbarkeit>(
            groupValue: _sicht,
            onChanged: (s) => setState(() => _sicht = s ?? _sicht),
            child: Column(
              children: [
                for (final s in Sichtbarkeit.values) RadioListTile<Sichtbarkeit>(value: s, title: Text(s.text), contentPadding: EdgeInsets.zero),
              ],
            ),
          ),
          if (_sicht == Sichtbarkeit.oeffentlich)
            const Hinweis(
              'Achtung: Öffentlich heisst, jede Person im Internet kann diese Mitteilung samt Bildern lesen, auch ohne Anmeldung. '
              'Keine Namen, Schäden oder Fotos aus Wohnungen.',
              art: HinweisArt.warnung,
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Wichtig'),
            subtitle: const Text('Bewohner, die Benachrichtigungen eingeschaltet haben, bekommen sie aufs Gerät.'),
            value: _wichtig,
            onChanged: (v) => setState(() => _wichtig = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Oben anheften'),
            value: _angeheftet,
            onChanged: (v) => setState(() => _angeheftet = v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.event_busy_outlined, color: f.onSurfaceVariant),
            title: Text(_bis == null ? 'Gültig bis: unbegrenzt' : 'Gültig bis: $_bis'),
            trailing: _bis == null ? null : IconButton(tooltip: 'Datum entfernen', onPressed: () => setState(() => _bis = null), icon: const Icon(Icons.clear)),
            onTap: _datum,
          ),
          if (_laeuft) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}

String _bisText(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : tagText(d);
}
