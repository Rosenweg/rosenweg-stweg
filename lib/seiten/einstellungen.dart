// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../abfrage.dart';
import '../daten.dart';

/// Benachrichtigungen: je Gemeinschaft ein Schalter (Opt-in, standardmaessig aus).
/// Es kommen nur Mitteilungen mit dem Haeckchen "wichtig".
class EinstellungenSeite extends StatefulWidget {
  const EinstellungenSeite({super.key, required this.sitzung, required this.liste, this.speicher});
  final RosenwegSitzung sitzung;
  final List<Gemeinschaft> liste;
  final AppSpeicher? speicher;

  @override
  State<EinstellungenSeite> createState() => _EinstellungenSeiteState();
}

class _EinstellungenSeiteState extends State<EinstellungenSeite> {
  Set<int>? _an;

  @override
  void initState() {
    super.initState();
    pushLesen(widget.speicher).then((s) => mounted ? setState(() => _an = s) : null);
  }

  Future<void> _umschalten(int nr, bool an) async {
    final neu = {...?_an};
    an ? neu.add(nr) : neu.remove(nr);
    setState(() => _an = neu);
    await pushSchreiben(neu, widget.speicher);
    if (an) {
      // beim ersten Einschalten um die Erlaubnis des Systems bitten
      try {
        await Benachrichtigung.erlaubnisFragen();
      } catch (e) {
        Protokoll.schreiben('Erlaubnis', e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final an = _an;
    return Scaffold(
      appBar: AppBar(title: const Text('Benachrichtigungen')),
      body: an == null
          ? const LadeAnzeige()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Du bekommst eine Benachrichtigung, wenn der Ausschuss oder die Verwaltung eine Mitteilung als „wichtig“ markiert. '
                    'Alles andere siehst du beim Öffnen der App.'),
                const SizedBox(height: 8),
                for (final g in widget.liste)
                  SwitchListTile(
                    title: Text(g.name),
                    subtitle: g.adresse.isEmpty ? null : Text(g.adresse),
                    value: an.contains(g.nr),
                    onChanged: (v) => _umschalten(g.nr, v),
                  ),
                SwitchListTile(
                  title: const Text('Kooperation'),
                  value: an.contains(kooperationNr),
                  onChanged: (v) => _umschalten(kooperationNr, v),
                ),
                const SizedBox(height: 8),
                Text('Android prüft etwa alle 15 Minuten, iOS wann es dem System passt, am Computer alle 5 Minuten, solange die App läuft.',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
    );
  }
}
