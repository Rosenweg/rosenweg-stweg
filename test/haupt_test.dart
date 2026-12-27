// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_stweg/abfrage.dart';
import 'package:rosenweg_stweg/app.dart';
import 'package:rosenweg_stweg/attrappe.dart';
import 'package:rosenweg_stweg/daten.dart';
import 'package:rosenweg_stweg/seiten/haupt.dart';
import 'package:rosenweg_stweg/stweg_api.dart';
import 'package:rosenweg_stweg/verweise.dart';

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);

  Future<Attrappe> zeigen(WidgetTester t, {Attrappe? a, Size groesse = const Size(412, 2600), AppSpeicher? sp}) async {
    t.view.physicalSize = groesse;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    a ??= Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    await t.pumpWidget(RosenwegRahmen(sitzung: s, inhalt: (_) => Haupt(sitzung: s, speicher: sp ?? AppSpeicher.imSpeicher())));
    await t.pumpAndSettle();
    return a;
  }

  testWidgets('Übersicht: Gemeinschaft, Mitteilungen mit Schildern, Termine, Sprünge', (t) async {
    final a = await zeigen(t);
    expect(a.anfragen.any((r) => r.pfad == '/api/stweg/meine'), isTrue);
    expect(find.text('Treppenhaus wird gestrichen'), findsOneWidget);
    expect(find.text('Wichtig'), findsOneWidget);
    expect(find.text('Nur Eigentümer'), findsNothing); // Schild kurz: "Eigentümer"
    expect(find.text('Eigentümer'), findsOneWidget);
    expect(find.text('Öffentlich'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Nächste Termine'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Eigentümerversammlung'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Waschküche'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Reparatur'), findsOneWidget);
    expect(find.text('Unterlagen'), findsOneWidget);
  });

  testWidgets('Umschalter: MEG, Auswahl wird gemerkt, Kooperation ohne Schreibknopf', (t) async {
    final sp = AppSpeicher.imSpeicher();
    await zeigen(t, sp: sp);
    expect(find.text('Mitteilung'), findsOneWidget); // Ausschuss STWEG 3: darf schreiben
    await t.tap(find.text('Kooperation'));
    await t.pumpAndSettle();
    expect(find.text('Mitteilung'), findsNothing);
    expect(await sp.lesen('auswahl'), 0);
    await t.tap(find.text('MEG'));
    await t.pumpAndSettle();
    expect(await sp.lesen('auswahl'), 8);
  });

  testWidgets('Ohne Schreibrecht kein Knopf und kein Bearbeiten', (t) async {
    final a = Attrappe(mitteilungenRecht: null);
    // die Attrappe antwortet mit darf=true nur bei write
    await zeigen(t, a: a);
    expect(find.text('Mitteilung'), findsNothing);
    expect(find.byTooltip('Bearbeiten'), findsNothing);
  });

  testWidgets('Mitteilung schreiben: Pflichtfeld, öffentlich warnt, speichert mit Sichtbarkeit', (t) async {
    final a = await zeigen(t);
    await t.tap(find.text('Mitteilung'));
    await t.pumpAndSettle();
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    expect(find.text('Bitte einen Titel eingeben.'), findsOneWidget);
    expect(find.text('Bitte einen Text eingeben.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Titel'), 'Velokeller geräumt');
    await t.enterText(find.widgetWithText(TextField, 'Text'), 'Bitte **nichts** abstellen.');
    await t.ensureVisible(find.text('Öffentlich (jede Person im Internet)'));
    await t.tap(find.text('Öffentlich (jede Person im Internet)'));
    await t.pumpAndSettle();
    expect(find.textContaining('jede Person im Internet kann diese Mitteilung', skipOffstage: false), findsOneWidget);
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    expect(find.text('Öffentlich veröffentlichen?'), findsOneWidget);
    await t.tap(find.text('Abbrechen'));
    await t.pumpAndSettle();
    expect(a.anfragen.any((r) => r.methode == 'POST'), isFalse);
    // wieder auf Bewohner (Vorgabe) und wichtig
    await t.ensureVisible(find.text('Bewohner der STWEG'));
    await t.tap(find.text('Bewohner der STWEG'));
    await t.ensureVisible(find.text('Wichtig'));
    await t.tap(find.text('Wichtig'));
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    final post = a.anfragen.lastWhere((r) => r.methode == 'POST');
    expect(post.pfad, '/api/stweg/3/mitteilungen');
    final k = post.koerper as Map;
    expect(k['sichtbarkeit'], 'bewohner');
    expect(k['wichtig'], isTrue);
    expect(k['titel'], 'Velokeller geräumt');
    expect(find.text('Velokeller geräumt'), findsOneWidget);
  });

  testWidgets('Kontakte: Hausverwaltung, Ausschuss, Liste, Suche; PDF-Knopf', (t) async {
    await zeigen(t);
    await t.tap(find.text('Kontakte'));
    await t.pumpAndSettle();
    expect(find.text('Muster Verwaltungen AG'), findsOneWidget);
    expect(find.text('Max Beispiel'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Probe');
    await t.pumpAndSettle();
    expect(find.text('Max Beispiel'), findsNothing);
    expect(find.text('Lea Probe'), findsOneWidget);
  });

  testWidgets('Haus: Wohnungen, MEG mit Einstellplätzen', (t) async {
    await zeigen(t);
    await t.tap(find.text('Haus'));
    await t.pumpAndSettle();
    expect(find.text('9.1OG.1'), findsOneWidget);
    await t.tap(find.text('MEG'));
    await t.pumpAndSettle();
    expect(find.text('Einstellplätze'), findsOneWidget);
    expect(find.text('Platz 2'), findsOneWidget);
  });

  testWidgets('Geteiltes Telefon: kein PDF, keine Benachrichtigungen im Menü, kein Bild', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = RosenwegSitzung(appAngaben, transport: Attrappe())..geteiltesTelefon = true;
    await s.starten();
    await t.pumpWidget(RosenwegRahmen(sitzung: s, inhalt: (_) => Haupt(sitzung: s, speicher: AppSpeicher.imSpeicher())));
    await t.pumpAndSettle();
    await t.tap(find.text('Kontakte'));
    await t.pumpAndSettle();
    expect(find.text('PDF'), findsNothing);
    await einstellungenOeffnen(t);
    expect(find.byKey(const Key('einstellungen-app')), findsNothing, reason: 'keine App-Abschnitte am geteilten Telefon');
    expect(find.text('Benachrichtigungen'), findsNothing);
  });

  testWidgets('Einstellungen: Benachrichtigungen je Gemeinschaft im Konto-Menue', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = RosenwegSitzung(appAngaben, transport: Attrappe());
    await s.starten();
    final sp = AppSpeicher.imSpeicher();
    await t.pumpWidget(RosenwegRahmen(sitzung: s, inhalt: (_) => Haupt(sitzung: s, speicher: sp)));
    await t.pumpAndSettle();
    await einstellungenOeffnen(t);
    await zeile(t, find.text('Kooperation'));
    expect(find.text('Benachrichtigungen'), findsOneWidget);
    await t.tap(find.text('Kooperation'));
    await t.pumpAndSettle();
    expect(await pushLesen(sp), contains(kooperationNr));
  });

  test('Sprünge: Waschküche nur mit Modul, ZEV nur STWEG 3, Projekte nicht für Mieter', () {
    const mieter = Gemeinschaft(nr: 5, name: 'STWEG 5', rollen: ['bewohner'], dokZugang: 'bewohner');
    final titel = sprungeFuer(mieter).map((s) => s.titel).toList();
    expect(titel, containsAll(['Termine', 'Unterlagen', 'Reparatur']));
    expect(titel, isNot(contains('Projekte')));
    expect(titel, isNot(contains('Waschküche')));
    expect(titel, isNot(contains('ZEV')));
    const eig = Gemeinschaft(nr: 3, name: 'STWEG 3', rollen: ['eigentuemer'], module: ['waschkueche'], dokZugang: 'voll');
    expect(sprungeFuer(eig).map((s) => s.titel), containsAll(['Projekte', 'Waschküche', 'ZEV', 'Energie']));
    const meg = Gemeinschaft(nr: 8, name: 'MEG', rollen: ['eigentuemer'], dokZugang: 'voll');
    expect(sprungeFuer(meg).map((s) => s.titel), isNot(contains('Reparatur')));
  });

  test('Benachrichtigung: nur wichtig, nur mit Opt-in, nicht beim ersten Lauf', () async {
    Benachrichtigung.attrappe = [];
    final sp = AppSpeicher.imSpeicher();
    final hg = AppSpeicher.imSpeicher();
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    Future<void> lauf() => stwegAbfrage(HintergrundKontext(sitzung: s, speicher: hg, imHintergrund: false));
    // ohne Opt-in keine Anfrage
    await lauf();
    expect(a.anfragen.where((r) => r.pfad.contains('mitteilungen')), isEmpty);
    // mit Opt-in: erster Lauf merkt nur
    final zuvor = await AppSpeicher.app(einstellungsSpeicher);
    await pushSchreiben({3}, zuvor);
    await lauf();
    expect(a.anfragen.any((r) => r.pfad == '/api/stweg/3/mitteilungen?wichtig=1'), isTrue);
    expect(Benachrichtigung.attrappe, isEmpty);
    // neue wichtige Mitteilung -> eine Benachrichtigung
    await StwegApi(s).speichern(3, felder: {'titel': 'Wasser abgestellt', 'text': 'Morgen 8–10 Uhr', 'wichtig': true});
    await lauf();
    expect(Benachrichtigung.attrappe!.length, 1);
    expect(Benachrichtigung.attrappe!.single.titel, 'Wasser abgestellt');
    expect(Benachrichtigung.attrappe!.single.ziel, startsWith('mitteilung/3/'));
    await lauf();
    expect(Benachrichtigung.attrappe!.length, 1); // nicht nochmals
    // geloescht: verschwindet
    final id = int.parse(Benachrichtigung.attrappe!.single.ziel!.split('/').last);
    await StwegApi(s).loeschen(3, id);
    await lauf();
    expect(Benachrichtigung.attrappe, isEmpty);
    // fuer die STWEG ausgeschaltet: verschwindet auch
    await StwegApi(s).speichern(3, felder: {'titel': 'Lift steht', 'text': 'Heute', 'wichtig': true});
    await lauf();
    expect(Benachrichtigung.attrappe!.single.titel, 'Lift steht');
    await pushSchreiben(const {}, zuvor);
    await lauf();
    expect(Benachrichtigung.attrappe, isEmpty);
    expect(sp, isNotNull);
  });
}

/// Konto-Menue → „Einstellungen“ (Seite der Basis mit den Abschnitten der App).
Future<void> einstellungenOeffnen(WidgetTester t) async {
  await t.tap(find.byTooltip('Konto'));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('konto-einstellungen')));
  await t.pumpAndSettle();
}

/// Auf der Einstellungsseite bis zur Zeile scrollen (die Abschnitte der App
/// stehen unter dem Rosenweg-Teil).
Future<void> zeile(WidgetTester t, Finder f) async {
  final liste = find.descendant(of: find.byType(RosenwegEinstellungenSeite), matching: find.byType(Scrollable));
  await t.scrollUntilVisible(f, 200, scrollable: liste.first);
  await t.pumpAndSettle();
}
