import 'dart:convert';

import 'package:enfoque_app_mobile/l10n/app_localizations.dart';
import 'package:enfoque_app_mobile/main.dart';
import 'package:enfoque_app_mobile/screens/inicio_logica.dart';
import 'package:enfoque_app_mobile/services/arranque_invitado.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:norday_flutter_core/norday_flutter_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'montaje.dart';

/// El canal del almacén seguro (flutter_secure_storage), que el splash usa para
/// leer el token.
const canalAlmacenSeguro = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

/// El arranque sin cuenta: el splash entra como invitado la primera vez, o
/// al volver a un invitado guardado, y manda al login en cualquier otro caso.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  // La elección de identidad pide el catálogo a la red: sin esto, la pantalla
  // cae en su vista de error y no sale «Ya tengo cuenta».
  final catalogoFalso = MockClient((p) async {
    if (p.url.path.endsWith('/gamificacion/productos/catalogo')) {
      final catalogo = [
        for (final c in [
          'TEMA_PROFUNDIDAD',
          'TEMA_NEOTOKYO_PLUS',
          'TEMA_DULCE',
        ])
          {'codigo': c, 'productoId': c.length, 'activo': true},
      ];
      return http.Response(jsonEncode(catalogo), 200);
    }
    return http.Response('{}', 200);
  });
  http.runWithClient(() => ApiServiceCore.cliente, () => catalogoFalso);
  late AppLocalizations l;
  late NordayCoreLocalizations c;
  var entradas = 0;
  var guardado = false;

  setUpAll(() async {
    await initializeDateFormatting();
    l = await AppLocalizations.delegate.load(const Locale('es'));
    c = await NordayCoreLocalizations.delegate.load(const Locale('es'));
  });

  setUp(() {
    entradas = 0;
    guardado = false;
    // Sin almacén seguro de prueba, la lectura del token no vuelve y el splash
    // se queda esperando: el almacén responde siempre «sin valor», como en un
    // móvil sin sesión. Es el canal del plugin, sin importar el paquete.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canalAlmacenSeguro, (_) async => null);
    // El splash mira antes la versión mínima: sin red, que deje pasar.
    VersionMinimaService.leerVersionInstalada = () async => 10;
    VersionMinimaService.pedirVersionMinima = (_) async => 1;
    ArranqueInvitado.hayInvitadoGuardado = () async => guardado;
    ArranqueInvitado.entrar = () async {
      entradas++;
      return (
        usuario: Usuario(
          usuarioId: 7,
          nombre: 'Invitado',
          username: 'invitado',
          email: 'i@norday.invalid',
          token: 't',
          proveedorAuth: 'INVITADO',
        ),
        esNuevo: true,
        posee: false,
      );
    };
  });
  tearDown(() {
    ArranqueInvitado.restaurar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canalAlmacenSeguro, null);
  });

  Future<void> arrancar(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final m = Montaje(tester);
    await tester.pumpWidget(m.app(const SplashScreen()));
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<bool?> marca() async => (await SharedPreferences.getInstance())
      .getBool(ArranqueInvitado.claveArranqueHecho);

  testWidgets('primera vez: entra como invitado, guarda la marca y abre la '
      'elección con «Ya tengo cuenta»', (tester) async {
    await arrancar(tester, {});
    expect(entradas, 1);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(EleccionIdentidadScreen), findsOneWidget);
    expect(find.text(c.identidadYaTengoCuenta), findsOneWidget);
    expect(await marca(), isTrue);
  });

  testWidgets('sin token, con señal de uso anterior y sin invitado guardado: '
      'va al login', (tester) async {
    await arrancar(tester, {claveRondas: 2});
    expect(entradas, 0);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await marca(), isNull);
  });

  testWidgets('con la marca puesta y sin invitado guardado: va al login', (
    tester,
  ) async {
    await arrancar(tester, {ArranqueInvitado.claveArranqueHecho: true});
    expect(entradas, 0);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('con un invitado guardado: entra como invitado', (tester) async {
    guardado = true;
    await arrancar(tester, {claveRondas: 2});
    expect(entradas, 1);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(EleccionIdentidadScreen), findsOneWidget);
  });

  testWidgets('si entrar como invitado lanza: va al login y no guarda la '
      'marca', (tester) async {
    ArranqueInvitado.entrar = () async {
      entradas++;
      throw StateError('sin red');
    };
    await arrancar(tester, {});
    expect(entradas, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await marca(), isNull);
  });

  testWidgets('«Ya tengo cuenta» lleva al login', (tester) async {
    await arrancar(tester, {});
    await tester.tap(find.text(c.identidadYaTengoCuenta));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(EleccionIdentidadScreen), findsNothing);
    expect(l.appNombre, isNotEmpty);
  });
}
