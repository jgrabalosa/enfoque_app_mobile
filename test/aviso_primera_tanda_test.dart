import 'package:enfoque_app_mobile/l10n/app_localizations.dart';
import 'package:enfoque_app_mobile/screens/home_shell.dart';
import 'package:enfoque_app_mobile/screens/inicio_logica.dart';
import 'package:enfoque_app_mobile/screens/resultado_screen.dart';
import 'package:enfoque_app_mobile/services/arranque_invitado.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:norday_flutter_core/norday_flutter_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'montaje.dart';

/// «Guarda a Nori» tras la primera tanda terminada de un invitado.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late AppLocalizations l;
  final origenes = <String>[];

  setUpAll(() async {
    await initializeDateFormatting();
    l = await AppLocalizations.delegate.load(const Locale('es'));
  });

  setUp(() {
    origenes.clear();
    ArranqueInvitado.mostrarHoja =
        (context, {required origen, required destinoTrasLogin}) async {
          origenes.add(origen);
          return ResultadoGuardaANori.masTarde;
        };
  });
  tearDown(ArranqueInvitado.restaurar);

  Future<void> asentar(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<Montaje> montar(WidgetTester tester, Map<String, Object> prefs) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({claveRondas: 1, ...prefs});
    final m = Montaje(tester);
    await m.tanda.cargar();
    await tester.pumpWidget(m.app(const HomeShell()));
    await asentar(tester);
    return m;
  }

  /// Empieza, acaba la tanda de una ronda y pulsa «Listo».
  Future<void> tandaYListo(WidgetTester tester, Montaje m) async {
    await tester.tap(find.text(l.inicioEmpezar));
    await asentar(tester);
    m.reloj.avanzar(const Duration(minutes: 25));
    await tester.pump(const Duration(seconds: 1));
    await asentar(tester);
    expect(find.byType(ResultadoScreen), findsOneWidget);
    await tester.tap(find.text(l.resultadoListo));
    await asentar(tester);
    expect(find.byType(ResultadoScreen), findsNothing);
  }

  testWidgets('invitado: «Listo» abre la hoja con primera_tanda, una vez; la '
      'segunda tanda no', (tester) async {
    final m = await montar(tester, {'proveedorAuth': 'INVITADO'});
    await tandaYListo(tester, m);
    expect(origenes, ['primera_tanda']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(ArranqueInvitado.claveMuroPrimeraTanda), isTrue);

    await tandaYListo(tester, m);
    expect(origenes, ['primera_tanda']);
  });

  testWidgets('invitado con la marca ya puesta: nada', (tester) async {
    final m = await montar(tester, {
      'proveedorAuth': 'INVITADO',
      ArranqueInvitado.claveMuroPrimeraTanda: true,
    });
    await tandaYListo(tester, m);
    expect(origenes, isEmpty);
  });

  testWidgets('cuenta normal: nunca, ni marca', (tester) async {
    final m = await montar(tester, {'proveedorAuth': 'LOCAL'});
    await tandaYListo(tester, m);
    expect(origenes, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(ArranqueInvitado.claveMuroPrimeraTanda), isFalse);
  });

  testWidgets('«Otra igual» no dispara el aviso', (tester) async {
    final m = await montar(tester, {'proveedorAuth': 'INVITADO'});
    await tester.tap(find.text(l.inicioEmpezar));
    await asentar(tester);
    m.reloj.avanzar(const Duration(minutes: 25));
    await tester.pump(const Duration(seconds: 1));
    await asentar(tester);
    await tester.tap(find.text(l.resultadoOtraIgual));
    await asentar(tester);
    expect(origenes, isEmpty);
    await m.motor.rendirse();
    await asentar(tester);
  });
}
