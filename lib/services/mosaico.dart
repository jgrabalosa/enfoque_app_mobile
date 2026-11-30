import 'dart:async';

import 'package:norday_flutter_core/norday_flutter_core.dart';

import 'controlador_enfoque.dart' show rondaDeDatos;
import 'tanda.dart';

/// Cuándo acaba lo que el mosaico de ajustes rápidos enseña («Termina a las
/// …»): el fin de la tanda entera, no el de la ronda.
///
/// - Con una sesión activa de una tanda, el fin de su ronda (inicio más sus
///   minutos) más, por cada ronda que falta, su descanso y sus minutos.
/// - En el descanso, el fin del descanso más lo que falta: los minutos de
///   cada ronda que queda y el descanso entre una y otra (no hay descanso
///   después de la última).
/// - Una sesión suelta o de una sola ronda, su propio fin.
/// - Sin nada en marcha, `null`.
DateTime? finDeLaTanda({Tanda? tanda, SesionConcentracion? sesion}) {
  final inicio = sesion?.inicioUtc;
  if (sesion != null && sesion.estado.activa && inicio != null) {
    final finRonda = inicio.add(sesion.duracionObjetivo);
    final ronda = rondaDeDatos(sesion.datosApp);
    if (tanda == null || ronda == null) return finRonda;
    final faltan = ronda.de - ronda.n;
    return finRonda.add(
      Duration(minutes: faltan * (tanda.descanso + tanda.minutos)),
    );
  }
  final t = tanda;
  final fin = t?.finDescansoUtc;
  if (t != null && fin != null) {
    final faltan = t.rondas - t.ronda;
    if (faltan <= 0) return fin;
    return fin.add(
      Duration(minutes: faltan * t.minutos + (faltan - 1) * t.descanso),
    );
  }
  return null;
}

/// Lo que se manda a Android: si hay algo en marcha y, si lo hay, cuándo
/// acaba. En `canal_sistema.dart`, `EventosSistema.mosaicoEstado`.
typedef PublicarMosaicoFn =
    Future<void> Function({required bool activa, int? finMs});

/// Le dice al mosaico lo que hay en marcha, cada vez que cambia la sesión o
/// la tanda, y al arrancar (sin nada, `activa: false`). Un mosaico que no
/// sabe el fin no enseña nada: la hora solo se manda con la sesión activa o
/// con la tanda en el descanso.
class PublicadorMosaico {
  PublicadorMosaico({
    required this.motor,
    required this.tanda,
    required PublicarMosaicoFn publicar,
    DateTime Function()? ahoraUtc,
  }) : _enviar = publicar,
       _ahoraUtc = ahoraUtc ?? (() => DateTime.now().toUtc()) {
    motor.sesion.addListener(this.publicar);
    tanda.tanda.addListener(this.publicar);
  }

  final MotorSesion motor;
  final ControladorTanda tanda;
  final PublicarMosaicoFn _enviar;
  final DateTime Function() _ahoraUtc;

  /// Manda el estado de ahora. Se llama sola al cambiar algo, y una vez al
  /// arrancar.
  void publicar() {
    final fin = finDeLaTanda(
      tanda: tanda.tanda.value,
      sesion: motor.sesion.value,
    );
    final activa = fin != null && fin.isAfter(_ahoraUtc());
    final finMs = activa ? fin.millisecondsSinceEpoch : null;
    unawaited(_enviar(activa: activa, finMs: finMs));
  }

  void dispose() {
    motor.sesion.removeListener(publicar);
    tanda.tanda.removeListener(publicar);
  }
}
