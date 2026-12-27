// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../abfrage.dart';
import '../daten.dart';

/// Benachrichtigungen: je Gemeinschaft ein Schalter (Opt-in, standardmaessig aus).
/// Es kommen nur Mitteilungen mit dem Haeckchen "wichtig". Abschnitt der
/// Einstellungsseite der Basis (Konto-Menue → „Einstellungen“); nicht auf
/// geteilten Telefonen.
class BenachrichtigungenAbschnitt extends StatefulWidget {
  const BenachrichtigungenAbschnitt({super.key, required this.liste, this.speicher});
  final List<Gemeinschaft> liste;
  final AppSpeicher? speicher;

  @override
  State<BenachrichtigungenAbschnitt> createState() => _BenachrichtigungenAbschnittState();
}

class _BenachrichtigungenAbschnittState extends State<BenachrichtigungenAbschnitt> {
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
    return EinstellungsAbschnitt(
      titel: 'Benachrichtigungen',
      symbol: Icons.notifications_outlined,
      erklaerung: 'Sie bekommen eine Benachrichtigung, wenn der Ausschuss oder die Verwaltung eine Mitteilung als „wichtig“ markiert. '
          'Alles andere sehen Sie beim Öffnen der App.',
      zeilen: an == null
          ? const [LadeAnzeige()]
          : [
              for (final g in widget.liste)
                EinstellungsSchalter(
                  titel: g.name,
                  untertitel: g.adresse.isEmpty ? null : g.adresse,
                  wert: an.contains(g.nr),
                  onChanged: (v) => _umschalten(g.nr, v),
                ),
              EinstellungsSchalter(
                titel: 'Kooperation',
                wert: an.contains(kooperationNr),
                onChanged: (v) => _umschalten(kooperationNr, v),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Android prüft etwa alle 15 Minuten, iOS wann es dem System passt, am Computer alle 5 Minuten, solange die App läuft.',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
    );
  }
}
