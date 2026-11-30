package com.norday.enfoque

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.text.format.DateFormat
import java.util.Date

/**
 * El mosaico de ajustes rápidos de Norday Focus (T-092): tócalo y empieza la
 * última elección de Inicio, sin hábito. Con una sesión o una tanda en marcha,
 * dice a qué hora acaba.
 *
 * Lo que guarda Dart (`MainActivity`, «mosaicoEstado») está en unas
 * SharedPreferences propias; aquí solo se lee.
 * https://developer.android.com/develop/ui/views/quicksettings-tile
 * https://developer.android.com/reference/android/service/quicksettings/TileService
 */
class MosaicoFocus : TileService() {

    /**
     * Cada vez que el panel de ajustes se abre: el estado guardado. Sin nada en
     * marcha, o con el fin ya pasado, inactivo y sin subtítulo.
     * https://developer.android.com/reference/android/service/quicksettings/TileService#onStartListening()
     */
    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val finMs = prefs.getLong(CLAVE_FIN, 0L)
        val vigente =
            prefs.getBoolean(CLAVE_ACTIVA, false) && finMs > System.currentTimeMillis()
        if (vigente) {
            tile.state = Tile.STATE_ACTIVE
            // setSubtitle es de API 29; por debajo, el mosaico va sin subtítulo.
            // https://developer.android.com/reference/android/service/quicksettings/Tile#setSubtitle(java.lang.CharSequence)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                // La hora en el formato y la zona del móvil.
                // https://developer.android.com/reference/android/text/format/DateFormat#getTimeFormat(android.content.Context)
                val hora = DateFormat.getTimeFormat(this).format(Date(finMs))
                tile.subtitle = getString(R.string.mosaico_termina, hora)
            }
        } else {
            tile.state = Tile.STATE_INACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.subtitle = null
            }
        }
        tile.updateTile()
    }

    /**
     * Un toque. Con el móvil bloqueado, primero se pide desbloquear (y solo
     * entonces se abre): nada de abrir sobre la pantalla de bloqueo.
     * https://developer.android.com/reference/android/service/quicksettings/TileService#isLocked()
     * https://developer.android.com/reference/android/service/quicksettings/TileService#unlockAndRun(java.lang.Runnable)
     */
    override fun onClick() {
        super.onClick()
        if (isLocked) {
            unlockAndRun { abrirFocus() }
        } else {
            abrirFocus()
        }
    }

    /**
     * Abre MainActivity con un intent explícito y la acción propia, que no
     * tiene filtro público: nadie más puede empezar una sesión con ella.
     * En API 34 o más, con un PendingIntent inmutable:
     * https://developer.android.com/reference/android/service/quicksettings/TileService#startActivityAndCollapse(android.app.PendingIntent)
     * Antes, con el intent y FLAG_ACTIVITY_NEW_TASK:
     * https://developer.android.com/reference/android/service/quicksettings/TileService#startActivityAndCollapse(android.content.Intent)
     */
    private fun abrirFocus() {
        val intent = Intent(this, MainActivity::class.java).apply {
            action = ACCION_EMPEZAR
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            // https://developer.android.com/reference/android/app/PendingIntent#FLAG_IMMUTABLE
            val pendiente = PendingIntent.getActivity(
                this,
                0,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            startActivityAndCollapse(pendiente)
        } else {
            @Suppress("DEPRECATION", "StartActivityAndCollapseDeprecated")
            startActivityAndCollapse(intent)
        }
    }

    companion object {
        /** La acción que abre Focus desde el mosaico. Sin filtro público. */
        const val ACCION_EMPEZAR = "com.norday.enfoque.EMPEZAR_DESDE_MOSAICO"

        /** Las SharedPreferences donde Dart deja el estado del mosaico. */
        const val PREFS = "com.norday.enfoque.mosaico"
        const val CLAVE_ACTIVA = "activa"
        const val CLAVE_FIN = "finMs"
    }
}
