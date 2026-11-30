import 'dart:async';

import 'package:enfoque_app_mobile/services/canal_sistema.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// El contrato del mosaico con MainActivity.kt por el canal
/// com.norday.enfoque/sistema: `mosaicoInicial` (Android → Dart, una vez),
/// `mosaico` (con la app abierta) y `mosaicoEstado` (Dart → Android).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mensajero =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> llamadas;

  void simular(Future<Object?>? Function(MethodCall) contestar) {
    llamadas = [];
    mensajero.setMockMethodCallHandler(canalSistema, (llamada) {
      llamadas.add(llamada);
      return contestar(llamada);
    });
  }

  tearDown(() => mensajero.setMockMethodCallHandler(canalSistema, null));

  group('mosaicoInicial', () {
    test('true cuando el arranque vino del mosaico', () async {
      simular((_) async => true);
      expect(await EventosSistema().mosaicoInicial(), isTrue);
      expect(llamadas.single.method, 'mosaicoInicial');
    });

    test('false cuando no', () async {
      simular((_) async => false);
      expect(await EventosSistema().mosaicoInicial(), isFalse);
    });

    test('sin respuesta o sin la parte nativa, false', () async {
      simular((_) async => null);
      expect(await EventosSistema().mosaicoInicial(), isFalse);
      mensajero.setMockMethodCallHandler(canalSistema, null);
      expect(await EventosSistema().mosaicoInicial(), isFalse);
    });
  });

  group('mosaicoEstado', () {
    test('manda activa y el fin en ms', () async {
      simular((_) async => null);
      await EventosSistema().mosaicoEstado(activa: true, finMs: 1234567890123);
      expect(llamadas.single.method, 'mosaicoEstado');
      expect(llamadas.single.arguments, {
        'activa': true,
        'finMs': 1234567890123,
      });
    });

    test('sin fin, no manda la clave finMs', () async {
      simular((_) async => null);
      await EventosSistema().mosaicoEstado(activa: false);
      expect(llamadas.single.arguments, {'activa': false});
    });

    test(
      'no lanza aunque el canal falle ni aunque no esté la parte nativa',
      () async {
        simular((_) async => throw PlatformException(code: 'x'));
        await EventosSistema().mosaicoEstado(activa: false);
        mensajero.setMockMethodCallHandler(canalSistema, null);
        await EventosSistema().mosaicoEstado(activa: true, finMs: 1);
      },
    );
  });

  test('mosaico llega desde Android con la app abierta', () async {
    final eventos = EventosSistema()..escuchar();
    var cuantos = 0;
    final s = eventos.mosaicos.listen((_) => cuantos++);

    final datos = const StandardMethodCodec().encodeMethodCall(
      const MethodCall('mosaico'),
    );
    final hecho = Completer<void>();
    await mensajero.handlePlatformMessage(
      canalSistema.name,
      datos,
      (_) => hecho.complete(),
    );
    await hecho.future;
    await Future<void>.delayed(Duration.zero);

    expect(cuantos, 1);
    await s.cancel();
    eventos.dispose();
  });
}
