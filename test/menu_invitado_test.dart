import 'package:enfoque_app_mobile/l10n/app_localizations.dart';
import 'package:enfoque_app_mobile/screens/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:norday_flutter_core/norday_flutter_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'montaje.dart';

/// El Menú de un invitado: «Guarda a Nori» arriba y sin «Cerrar sesión».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late AppLocalizations l;

  setUpAll(() async {
    await initializeDateFormatting();
    l = await AppLocalizations.delegate.load(const Locale('es'));
  });

  Future<void> abrirMenu(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final m = Montaje(tester);
    await tester.pumpWidget(m.app(const HomeShell()));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byIcon(LucideIcons.menu));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('invitado: sale «Guarda a Nori» arriba y no «Cerrar sesión»', (
    tester,
  ) async {
    await abrirMenu(tester, {'proveedorAuth': 'INVITADO'});
    expect(find.text(l.menuGuardaANori), findsOneWidget);
    expect(find.text(l.shellCerrarSesion), findsNothing);
    expect(find.text(l.menuNori), findsOneWidget);
    // Arriba del todo: por encima de Nori.
    expect(
      tester.getTopLeft(find.text(l.menuGuardaANori)).dy,
      lessThan(tester.getTopLeft(find.text(l.menuNori)).dy),
    );
  });

  testWidgets('cuenta normal: el menú como siempre', (tester) async {
    await abrirMenu(tester, {'proveedorAuth': 'LOCAL'});
    expect(find.text(l.menuGuardaANori), findsNothing);
    expect(find.text(l.shellCerrarSesion), findsOneWidget);
  });

  testWidgets('«Guarda a Nori» abre la hoja del core', (tester) async {
    await abrirMenu(tester, {'proveedorAuth': 'INVITADO'});
    await tester.tap(find.text(l.menuGuardaANori));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final c = await NordayCoreLocalizations.delegate.load(const Locale('es'));
    expect(find.text(c.guardaTitulo), findsOneWidget);
  });
}
