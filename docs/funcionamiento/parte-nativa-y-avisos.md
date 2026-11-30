# La parte nativa y los avisos locales

_Sacado del `CLAUDE.md` el 24-nov-2026 para que no pase de 200 líneas (D-38 del proyecto: lo que sale va a `docs/`). El `CLAUDE.md` dice cuándo leer este fichero._

## La parte nativa (`MainActivity.kt`)

Un solo canal, `com.norday.enfoque/sistema`, en los dos sentidos:

| Sentido | Método | Qué |
|---|---|---|
| Dart → Android | `monotonicoMs` | `SystemClock.elapsedRealtime()` |
| Dart → Android | `encendidaYDesbloqueada` | `PowerManager.isInteractive && !KeyguardManager.isKeyguardLocked` |
| Dart → Android | `abrir` | `{enlace?, paquete?}`: con enlace, `ACTION_VIEW` (+`setPackage`); sin enlace, `getLaunchIntentForPackage(paquete)`. `FLAG_ACTIVITY_NEW_TASK`. Devuelve si se abrió |
| Dart → Android | `enlaceInicial` | el enlace de arranque, una sola vez |
| Android → Dart | `desbloqueo` | `ACTION_USER_PRESENT` |
| Android → Dart | `enlace` | un enlace con la app abierta (`onNewIntent`) |

- **El receptor de `ACTION_USER_PRESENT` se registra en tiempo de ejecución**
  (en `onCreate`, se suelta en `onDestroy`), no en el manifest: Android 8+
  no entrega broadcasts implícitos a receptores de manifest y este no está
  entre las excepciones. Va con `RECEIVER_EXPORTED` en Android 13+ (es un
  broadcast protegido del sistema).
- **El enlace de entrada** `norday-enfoque://sesion?destino=habito&id=N`:
  intent-filter `VIEW`+`DEFAULT`+`BROWSABLE`, actividad `singleTop` y
  exportada. `flutter_deeplinking_enabled = false`: si no, Flutter empujaría
  la ruta del enlace en un Navigator sin rutas con nombre. El destino se
  aplica en Inicio en cuanto hay lista; si no está en ella, aviso y «Sin
  hábito». Si la app se abre desde Recientes
  (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`), el enlace del intent original se
  ignora.
- `<queries>` con `com.norday.habitos` y `com.norday.habitos.prueba`. La Focus
  de prueba abre la Habits de prueba.

Cada API va comentada en Kotlin con su URL de developer.android.com.

## Avisos locales

`flutter_local_notifications` 22.3.x (`">=22.3.3 <23.0.0"`), aquí y no en
el core (decisión del core del 15-nov-2026: en el core rompería el build de
Habits).

- Gracia: canal `enfoque_gracia`, importancia alta, `timeoutAfter = quedan`
  (caduca sola al vencer la gracia). Id fijo 7101.
- Fin: canal `enfoque_fin`, programado en UTC con
  `AndroidScheduleMode.inexactAllowWhileIdle`, sin alarmas exactas. Id fijo
  7102. Si el fin ya ha llegado, se muestra en el acto (el plugin rechaza
  fechas pasadas).
- Descanso: canal `enfoque_descanso`, como el de fin. Id fijo 7103.
- **En curso** (T-090): mientras hay sesión, el servicio en primer plano del
  plugin (`startForegroundService` / `stopForegroundService`). Canal
  `enfoque_en_curso`, importancia baja (sin sonido ni vibración), `ongoing`,
  `onlyAlertOnce`, pública en la pantalla bloqueada, con el cronómetro hacia
  atrás hasta el fin (`usesChronometer`, `chronometerCountDown`, `when`).
  Id fijo 7104. Título `appNombre`, texto `sesionRonda` si es una ronda; el
  destino nunca. Tocarla abre la actividad `singleTop` (el intent de
  lanzamiento del plugin, sin enlace: `MainActivity` no hace nada más).
  - Quién: `AvisoEnCursoLocal` detrás de la interfaz `AvisoEnCurso`, movida
    por `ControladorEnfoque.vigilarEnCurso()` (en `main()`, tras
    `MotorSesion.iniciar()`): se arranca cuando la sesión pasa a activa y se
    para cuando deja de estarlo, así que en el descanso está parada. Al
    arrancar sin sesión activa, se para por si quedó colgada.
  - Manifiesto: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE` y el
    `<service>` `com.dexterous.flutterlocalnotifications.ForegroundService`
    con `foregroundServiceType="specialUse"`, `stopWithTask="true"` y la
    `<property>` `PROPERTY_SPECIAL_USE_FGS_SUBTYPE`. Se arranca con
    `START_NOT_STICKY` y el tipo `specialUse`.
  - Si el plugin falla (sin permiso de avisos, Android que no deja arrancar
    el servicio), la sesión sigue igual. Por qué `specialUse`:
    `docs/decisiones/2026-11-27-notificacion-en-curso.md`.
- Sin `SCHEDULE_EXACT_ALARM`, sin `RECEIVE_BOOT_COMPLETED` ni el receptor de
  arranque del plugin: tras un reinicio la sesión está perdida y no hay fin
  que avisar. Sí `ScheduledNotificationReceiver`.
- **El toolchain es el de Habits** (`compileSdk = flutter.compileSdkVersion`,
  AGP 9.0.1, Gradle 9.1.0). Lo único que añade: desugaring con
  `desugar_jdk_libs:2.1.4` y `multiDexEnabled`, que pide la 22.3.3 en su
  README.
- El icono pequeño es `res/drawable/ic_stat_enfoque.xml`: un aro con una
  aguja, blanco sobre transparente, genérico y provisional. Protegido de R8
  en `res/raw/keep.xml`. Se sustituye por el definitivo cuando haya icono.


## El mosaico de ajustes rápidos (T-092)

`MosaicoFocus.kt` es un `TileService` declarado en el manifiesto con el permiso
`BIND_QUICK_SETTINGS_TILE` (lo pone el sistema, no otra app) y el filtro
`QS_TILE` (https://developer.android.com/develop/ui/views/quicksettings-tile).
No tiene `setShowWhenLocked`: con el móvil bloqueado pide desbloquear
(`unlockAndRun`) y solo entonces abre.

- **Al tocarlo** abre `MainActivity` con un intent **explícito** y la acción
  `com.norday.enfoque.EMPEZAR_DESDE_MOSAICO`, que no tiene `intent-filter`
  público: otra app no puede empezar una sesión con ella. En API 34 o más,
  `startActivityAndCollapse(PendingIntent)` con `FLAG_IMMUTABLE`; antes,
  `startActivityAndCollapse(Intent)` con `FLAG_ACTIVITY_NEW_TASK`.
- **Al mostrarse** (`onStartListening`) lee sus SharedPreferences
  (`com.norday.enfoque.mosaico`): `activa` y `finMs`. Activo con «Termina a las
  {hora}» (API 29 o más; por debajo, sin subtítulo), inactivo sin subtítulo.
- **`mosaicoInicial`** (Android → Dart, una vez): `true` si el arranque vino de
  la acción y no de Recientes (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`).
- **`mosaico`** (Android → Dart, evento): el toque con la app abierta
  (`onNewIntent`).
- **`mosaicoEstado`** (Dart → Android, `{activa, finMs}`): guarda el estado y
  pide `requestListeningState`. No lanza nunca.
- Dart atiende el toque en `HomeShell` (tiene el usuario): `decidirMosaico`
  en `inicio_logica.dart`. Sin usuario, nada; con sesión o tanda en marcha, la
  que hay; sin el permiso de avisos pedido, Inicio sin empezar; si no, empieza
  la última elección (técnica, minutos y rondas guardados) sin hábito.
- `finMs` es el fin de la **tanda entera** (`finDeLaTanda`, en `mosaico.dart`):
  el fin de la ronda en curso (inicio de la sesión más su duración) más, por
  cada ronda que falta, su descanso y sus minutos; en el descanso, el fin del
  descanso más lo que falta.

Por qué un intent explícito y sin abrir sobre el bloqueo: un enlace público
o `setShowWhenLocked` darían a cualquier app o a quien tenga el móvil en la
mano la posibilidad de empezar una sesión sin pasar por el desbloqueo. Ver
`docs/decisiones/2026-11-30-mosaico.md`.
