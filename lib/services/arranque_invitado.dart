import 'package:flutter/widgets.dart';
import 'package:norday_flutter_core/norday_flutter_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/inicio_logica.dart';

/// Lo que Focus hace con la cuenta de invitado al arrancar y al terminar la
/// primera tanda. Ver docs/funcionamiento/cuenta-invitado-focus.md.
class ArranqueInvitado {
  const ArranqueInvitado._();

  /// Marca: el arranque como invitado ya salió bien una vez en este móvil.
  static const String claveArranqueHecho = 'invitado_arranque_hecho';

  /// Marca: el aviso «Guarda a Nori» de la primera tanda ya se enseñó.
  static const String claveMuroPrimeraTanda = 'muro_primera_tanda_visto';

  /// Señales de que Focus ya se usó en este móvil. Las escribe la app al
  /// usarla y el cierre de sesión (`ApiServiceCore.logout`) no las borra:
  /// solo quita las claves de la sesión.
  ///
  /// - `enfoque_desfase_servidor_ms`: se escribe con la primera respuesta del
  ///   backend de Focus (al abrir Inicio), aunque no se toque nada.
  /// - La última configuración de Inicio (técnica, minutos de Libre, rondas):
  ///   al cambiar cualquiera de las tres.
  /// - `enfoque_permiso_avisos_pedido`: al pedir el permiso de avisos.
  static const List<String> clavesDeUsoAnterior = [
    'enfoque_desfase_servidor_ms',
    claveTecnica,
    claveMinutosLibre,
    claveRondas,
    'enfoque_permiso_avisos_pedido',
  ];

  /// Entrar como invitado. Sustituible en tests.
  @visibleForTesting
  static Future<({Usuario usuario, bool esNuevo, bool? posee})> Function()
  entrar = SesionInvitado.entrarComoInvitadoEnLaApp;

  /// Si este móvil guarda un invitado. Sustituible en tests.
  @visibleForTesting
  static Future<bool> Function() hayInvitadoGuardado =
      ApiServiceCore.hayInvitadoGuardado;

  /// Abre la hoja «Guarda a Nori». Sustituible en tests.
  @visibleForTesting
  static Future<ResultadoGuardaANori?> Function(
    BuildContext context, {
    required String origen,
    required Widget Function(BuildContext, bool) destinoTrasLogin,
  })
  mostrarHoja = GuardaANori.mostrar;

  @visibleForTesting
  static void restaurar() {
    entrar = SesionInvitado.entrarComoInvitadoEnLaApp;
    hayInvitadoGuardado = ApiServiceCore.hayInvitadoGuardado;
    mostrarHoja = GuardaANori.mostrar;
  }

  /// Si en este arranque, sin token, toca entrar como invitado: hay un
  /// invitado guardado, o es la primera vez en este móvil (ni la marca ni
  /// ninguna señal de uso anterior).
  static Future<bool> tocaEntrar(SharedPreferences prefs) async {
    if (await hayInvitadoGuardado()) return true;
    if (prefs.getBool(claveArranqueHecho) ?? false) return false;
    return !clavesDeUsoAnterior.any(prefs.containsKey);
  }

  /// Entra como invitado. Con éxito guarda la marca y devuelve el resultado;
  /// si lanza (sin red, 5xx), devuelve `null` y no guarda nada.
  static Future<({Usuario usuario, bool esNuevo, bool? posee})?> intentar(
    SharedPreferences prefs,
  ) async {
    try {
      final r = await entrar();
      await prefs.setBool(claveArranqueHecho, true);
      return r;
    } catch (_) {
      return null;
    }
  }

  /// Al pulsar «Listo» tras una tanda con la que Focus ya dio algo: si la
  /// sesión es de un invitado y el aviso no se enseñó nunca, guarda la marca y,
  /// cuando [alVolver] termina (la pantalla ya se fue), abre la hoja. [contexto]
  /// tiene que seguir montado tras irse la pantalla (el del `Overlay`).
  static Future<void> alTerminarTanda(
    BuildContext contexto,
    Future<void> alVolver, {
    required Widget Function(BuildContext, bool) destinoTrasLogin,
  }) async {
    if (!await ApiServiceCore.esInvitado()) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(claveMuroPrimeraTanda) ?? false) return;
    await prefs.setBool(claveMuroPrimeraTanda, true);
    await alVolver;
    if (!contexto.mounted) return;
    await mostrarHoja(
      contexto,
      origen: 'primera_tanda',
      destinoTrasLogin: destinoTrasLogin,
    );
  }
}
