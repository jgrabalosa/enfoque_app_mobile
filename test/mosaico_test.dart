import 'package:enfoque_app_mobile/screens/inicio_logica.dart';
import 'package:enfoque_app_mobile/services/mosaico.dart';
import 'package:enfoque_app_mobile/services/tanda.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'montaje.dart';

/// T-092: el mosaico de ajustes rÃ¡pidos. La funciÃ³n que decide quÃ© hace al
/// tocarlo, el fin de la tanda entera (lo que enseÃ±a Â«Termina a lasâ€¦Â») y el
/// estado que Dart le manda a Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('el fin de la tanda entera', () {
    testWidgets('una sesiÃ³n suelta: su propio fin', (tester) async {
      final m = Montaje(tester);
      await m.controlador.iniciar();
      await m.controlador.empezar(duracion: const Duration(minutes: 25));
      final fin = finDeLaTanda(tanda: null, sesion: m.motor.sesion.value);
      expect(fin, DateTime.utc(2026, 11, 16, 9, 25));
      await m.motor.rendirse();
    });

    testWidgets('una tanda de 2 Ã— 25 con 5 de descanso, al empezar: 55 min '
        'despuÃ©s del inicio', (tester) async {
      final m = Montaje(tester);
      await m.controlador.iniciar();
      await m.tanda.empezar(rondas: 2, minutos: 25, descanso: 5);
      final fin = finDeLaTanda(
        tanda: m.tanda.tanda.value,
        sesion: m.motor.sesion.value,
      );
      expect(fin, DateTime.utc(2026, 11, 16, 9, 55));
      await m.motor.rendirse();
    });

    test('en el descanso: el fin del descanso mÃ¡s lo que falta (25)', () {
      final tanda = Tanda(
        rondas: 2,
        ronda: 1,
        minutos: 25,
        descanso: 5,
        finDescansoUtc: DateTime.utc(2026, 11, 16, 9, 30),
      );
      expect(
        finDeLaTanda(tanda: tanda, sesion: null),
        DateTime.utc(2026, 11, 16, 9, 55),
      );
    });

    test('sin sesiÃ³n ni descanso, no hay fin', () {
      expect(finDeLaTanda(tanda: null, sesion: null), isNull);
    });
  });

  group('quÃ© hace el mosaico al tocarlo', () {
    DecisionMosaico decidir({
      bool hayUsuario = true,
      bool enMarcha = false,
      bool permisoPedido = true,
      String? tecnica,
      int? libre,
      int? rondas,
    }) => decidirMosaico(
      hayUsuario: hayUsuario,
      sesionOTandaEnMarcha: enMarcha,
      permisoPedido: permisoPedido,
      tecnicaGuardada: tecnica,
      minutosLibreGuardados: libre,
      rondasGuardadas: rondas,
    );

    test('sin usuario, no empieza nada', () {
      expect(decidir(hayUsuario: false).accion, AccionMosaico.nada);
    });

    test('con una sesiÃ³n o una tanda en marcha, enseÃ±a la que hay', () {
      expect(decidir(enMarcha: true).accion, AccionMosaico.verEnCurso);
    });

    test('sin el permiso de avisos pedido, abre Inicio y no empieza', () {
      expect(decidir(permisoPedido: false).accion, AccionMosaico.abrirInicio);
    });

    test('sin nada guardado, empieza Pomodoro: 1 ronda de 25 con 5 de '
        'descanso', () {
      final d = decidir();
      expect(d.accion, AccionMosaico.empezar);
      expect((d.rondas, d.minutos, d.descanso), (1, 25, 5));
    });

    test('Profundo con 3 rondas guardadas: 3 de 50 con 10 de descanso', () {
      final d = decidir(tecnica: 'profundo', rondas: 3);
      expect(d.accion, AccionMosaico.empezar);
      expect((d.rondas, d.minutos, d.descanso), (3, 50, 10));
    });

    test('Libre siempre es una ronda, con los minutos guardados', () {
      final d = decidir(tecnica: 'libre', libre: 45, rondas: 3);
      expect((d.rondas, d.minutos, d.descanso), (1, 45, 0));
    });

    test('los minutos de Libre se ajustan a las reglas (de 10 a 120)', () {
      expect(decidir(tecnica: 'libre', libre: 500).minutos, 120);
      expect(decidir(tecnica: 'libre', libre: 3).minutos, 10);
    });

    test('las rondas se ajustan a de 1 a 4', () {
      expect(decidir(tecnica: 'profundo', rondas: 9).rondas, 4);
      expect(decidir(tecnica: 'profundo', rondas: 0).rondas, 1);
    });
  });

  group('lo que Dart le dice a Android', () {
    testWidgets('empezar una tanda manda activa con su fin', (tester) async {
      final m = Montaje(tester);
      final mandados = <(bool, int?)>[];
      final publicador = PublicadorMosaico(
        motor: m.motor,
        tanda: m.tanda,
        ahoraUtc: () => m.reloj.utc,
        publicar: ({required activa, int? finMs}) async =>
            mandados.add((activa, finMs)),
      );
      addTearDown(publicador.dispose);
      await m.controlador.iniciar();

      await m.tanda.empezar(rondas: 2, minutos: 25, descanso: 5);
      publicador.publicar();

      expect(mandados.last, (
        true,
        DateTime.utc(2026, 11, 16, 9, 55).millisecondsSinceEpoch,
      ));
      await m.motor.rendirse();
    });

    testWidgets('rendirse manda activa false', (tester) async {
      final m = Montaje(tester);
      final mandados = <(bool, int?)>[];
      final publicador = PublicadorMosaico(
        motor: m.motor,
        tanda: m.tanda,
        ahoraUtc: () => m.reloj.utc,
        publicar: ({required activa, int? finMs}) async =>
            mandados.add((activa, finMs)),
      );
      addTearDown(publicador.dispose);
      await m.controlador.iniciar();
      await m.controlador.empezar(duracion: const Duration(minutes: 25));
      await m.motor.rendirse();
      publicador.publicar();

      expect(mandados.last.$1, isFalse);
    });

    testWidgets('arrancar sin sesiÃ³n manda activa false', (tester) async {
      final m = Montaje(tester);
      final mandados = <(bool, int?)>[];
      final publicador = PublicadorMosaico(
        motor: m.motor,
        tanda: m.tanda,
        ahoraUtc: () => m.reloj.utc,
        publicar: ({required activa, int? finMs}) async =>
            mandados.add((activa, finMs)),
      );
      addTearDown(publicador.dispose);
      publicador.publicar();

      expect(mandados.single, (false, null));
    });

    testWidgets('pedir empezar desde el mosaico avisa a Inicio, y soltarlo lo '
        'baja', (tester) async {
      final m = Montaje(tester);
      expect(m.servicios.mosaicoPedido.value, isFalse);
      m.servicios.pedirEmpezarDesdeMosaico();
      expect(m.servicios.mosaicoPedido.value, isTrue);
      m.servicios.soltarMosaicoPedido();
      expect(m.servicios.mosaicoPedido.value, isFalse);
    });
  });
}
