package com.app.fefu

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import android.util.AtomicFile
import android.util.Base64
import android.view.View
import android.widget.RemoteViews
import java.io.File
import java.io.IOException
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import org.json.JSONObject

/**
 * The lung on the phone's home screen (docs/adr/0040-home-screen-widget.md).
 *
 * The app sends its words and its picture ahead (lib/services/device_home_widget.dart).
 * This only lays them out, and changes from today's words to the later ones when the
 * day is over, because nobody may have opened the app by then.
 */
class LungWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            DAY_OVER, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED ->
                drawAll(context)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        drawAll(context)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = drawAll(context)

    companion object {
        private const val DAY_OVER = "com.app.fefu.DAY_OVER"

        /** One file, written whole or not at all, so that words and picture always match. */
        private fun file(context: Context) = AtomicFile(File(context.filesDir, "home_widget.json"))

        /** Keeps what the app sent, or forgets it all with null. */
        fun show(context: Context, sent: Map<String, Any?>?) {
            val file = file(context)
            if (sent == null) {
                file.delete()
            } else {
                val image = (sent["image"] as ByteArray?)?.let { Base64.encodeToString(it, 0) }
                val out = file.startWrite()
                try {
                    out.write(JSONObject(sent + ("image" to image)).toString().toByteArray())
                    file.finishWrite(out)
                } catch (e: IOException) {
                    file.failWrite(out)
                    throw e
                }
            }
            drawAll(context)
        }

        private fun drawAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, LungWidget::class.java))
            if (ids.isEmpty()) return

            val sent = try {
                JSONObject(String(file(context).readFully()))
            } catch (_: Exception) {
                null // Nothing yet, or not readable. The app sends it again.
            }
            // The calendar decides, not a moment, because the phone can travel.
            val today = LocalDate.now()
            val fresh = sent == null || sent.isNull("day") ||
                sent.getLong("day") == today.toEpochDay()
            val page = sent?.getJSONObject(if (fresh) "now" else "after")
            drawAgainAt(context, today.plusDays(1).atStartOfDay(ZoneId.systemDefault()))

            val image = if (sent == null || sent.isNull("image")) {
                null
            } else {
                Base64.decode(sent.getString("image"), 0)
                    .let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            }
            // Sets everything each time: the home screen keeps what is not mentioned.
            fun views(width: Int, height: Int): RemoteViews {
                val layout = layoutFor(width, height)
                // One row has no title. An older version of the app sent no words for it.
                val oneRow = layout == R.layout.lung_widget_low && page?.has("oneRow") == true
                return RemoteViews(context.packageName, layout).apply {
                    setOnClickPendingIntent(android.R.id.background, openHome(context))
                    fun say(view: Int, key: String, otherwise: Int) =
                        setTextViewText(view, page?.getString(key) ?: context.getString(otherwise))
                    say(R.id.title, "title", R.string.widget_title)
                    say(R.id.text, if (oneRow) "oneRow" else "text", R.string.widget_text)
                    say(R.id.note, "note", R.string.widget_note)
                    if (page == null) {
                        setImageViewResource(R.id.lung, R.drawable.launch_lung)
                    } else {
                        setImageViewBitmap(R.id.lung, image)
                    }
                    setContentDescription(
                        R.id.lung,
                        if (image == null) null else page?.getString("picture"),
                    )
                    val hasLung = page == null || image != null
                    setViewVisibility(R.id.lung, if (hasLung) View.VISIBLE else View.GONE)
                }
            }
            for (id in ids) {
                val size = manager.getAppWidgetOptions(id)
                fun dp(key: String) = size.getInt(key)
                // On its side, a phone makes a widget wider and lower.
                val onSide = views(
                    dp(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH),
                    dp(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT),
                )
                val upright = views(
                    dp(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH),
                    dp(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT),
                )
                manager.updateAppWidget(id, RemoteViews(onSide, upright))
            }
        }

        /** In dp. Both are 0 where the home screen does not tell its sizes. */
        private fun layoutFor(width: Int, height: Int) = when {
            height in 1..109 -> R.layout.lung_widget_low
            width > height * 5 / 4 -> R.layout.lung_widget_wide
            else -> R.layout.lung_widget_tall
        }

        /** Waits while the phone sleeps, because nobody looks then. */
        private fun drawAgainAt(context: Context, time: ZonedDateTime) {
            val intent = Intent(context, LungWidget::class.java).setAction(DAY_OVER)
            context.getSystemService(AlarmManager::class.java).setWindow(
                AlarmManager.RTC,
                time.toInstant().toEpochMilli(),
                10 * 60_000L, // The shortest that Android gives without asking the user.
                PendingIntent.getBroadcast(
                    context, 0, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }

        /** The address makes the app go Home, whatever it showed last. */
        private fun openHome(context: Context) = PendingIntent.getActivity(
            context, 0,
            Intent(Intent.ACTION_VIEW, Uri.parse("fefu:///"), context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
