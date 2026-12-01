# La cuenta de invitado en Focus

Focus sale sola y tiene que funcionar sin cuenta (24-nov-2026). Un móvil que
abre la app por primera vez entra como **invitado**: el backend crea una cuenta
sin correo y la app la guarda en el almacén seguro. Más tarde, la persona puede
guardar a Nori con una cuenta de verdad (`GuardaANori`) o decir que ya tiene
una («Ya tengo cuenta»). Este documento explica cómo arranca un invitado, qué
marcas guarda la app y por qué.

## Cómo arranca (`SplashScreen._checkSession`, `lib/main.dart`)

1. Versión mínima y sesión caducada, como siempre (esto va antes).
2. Si hay token guardado, la app entra con su cuenta, igual que antes. No cambia nada.
3. Si **no** hay token, `ArranqueInvitado.tocaEntrar(prefs)` decide:
   - **Sí** si hay un invitado guardado (`ApiServiceCore.hayInvitadoGuardado`):
     vuelve a entrar con él, aunque el móvil ya haya usado Focus.
   - **Sí** si es la primera vez en este móvil: ni la marca
     `invitado_arranque_hecho` ni ninguna señal de uso anterior
     (`clavesDeUsoAnterior`).
   - **No** en cualquier otro caso: va al login de siempre.
4. Si toca, `ArranqueInvitado.intentar(prefs)` llama a
   `SesionInvitado.entrarComoInvitadoEnLaApp`. Con éxito guarda la marca
   `invitado_arranque_hecho` y entra. Si lanza (sin red, 5xx), devuelve `null`,
   **no guarda la marca** y va al login.
5. La pantalla de destino de un invitado recién creado es la elección de
   identidad (`EleccionIdentidadScreen`) con el botón «Ya tengo cuenta» (ver abajo).

Así un móvil nunca se queda sin entrada: si el invitado no se crea, el login
es el mismo de siempre, y el siguiente arranque vuelve a intentarlo.

## Las marcas y las señales

| Clave | La escribe | Para qué |
|---|---|---|
| `invitado_arranque_hecho` | `intentar`, al entrar con éxito | Recuerda que el arranque como invitado ya salió bien en este móvil. Con ella puesta y sin invitado guardado, el arranque va al login. |
| `muro_primera_tanda_visto` | `alTerminarTanda`, al pulsar «Listo» en la primera tanda que cuenta | Hace que el aviso «Guarda a Nori» salga **una sola vez**. «Otra igual» no lo dispara. |

### Señales de uso anterior (`ArranqueInvitado.clavesDeUsoAnterior`)

Son claves que la app escribe al usar Focus. Si alguna existe, el móvil ya ha
usado la app, y un arranque sin token **no** debe crear un invitado nuevo
(sería volver a empezar de cero después de cerrar sesión):

- `enfoque_desfase_servidor_ms`: se escribe con la primera respuesta del backend
  de Focus, aunque no se toque nada. Es la señal más general.
- La última configuración de Inicio (`claveTecnica`, `claveMinutosLibre`,
  `claveRondas`): se escribe al cambiar cualquiera de las tres.
- `enfoque_permiso_avisos_pedido`: se escribe al pedir el permiso de avisos.

**Por qué estas y no otras.** El cierre de sesión (`ApiServiceCore.logout`)
borra solo las claves de la sesión: el token, el usuario y sus datos. Las
señales sobreviven al logout a propósito. Así, quien ya usó Focus y cerró
sesión vuelve al login y no a un invitado nuevo.

## «Ya tengo cuenta» (`yaTengoCuenta`, `lib/screens/home_shell.dart`)

En la elección de identidad del arranque como invitado, el botón lleva a
`ApiServiceCore.logout()` y luego a `LoginScreen` con `pushAndRemoveUntil`, que
quita toda la pila. El invitado recién creado se olvida; la persona entra con
su cuenta.

## El aviso «Guarda a Nori» tras la primera tanda

`ResultadoScreen._salir` (pulsar «Listo») llama a
`ArranqueInvitado.alTerminarTanda` solo si la sesión **cuenta** (completada o
terminada: `estado.cuenta`, no «tiene cuenta»). Dentro:

1. Si la sesión no es de un invitado, no hace nada (cuenta normal, nunca).
2. Si la marca `muro_primera_tanda_visto` ya está, no hace nada.
3. Pone la marca, espera a que la pantalla de resultado se cierre y abre la
   hoja `GuardaANori` con origen `primera_tanda`.

## Dónde está el código

- `lib/services/arranque_invitado.dart`: `tocaEntrar`, `intentar`,
  `alTerminarTanda`, las claves y las señales. Sus seams (`entrar`,
  `hayInvitadoGuardado`, `mostrarHoja`) son para los tests.
- `lib/main.dart`: `SplashScreen._checkSession` y el destino del invitado.
- `lib/screens/home_shell.dart`: `yaTengoCuenta`.
- `lib/screens/resultado_screen.dart`: el disparo tras «Listo».
- Tests: `test/arranque_invitado_test.dart`, `test/aviso_primera_tanda_test.dart`,
  `test/menu_invitado_test.dart`.
