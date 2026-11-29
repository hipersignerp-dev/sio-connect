package com.hipersign.sio_connect

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** What Noor feels right now, worked out from what the app saved (shared by both widgets). */
class NoorState(
    val cal: Calendar,
    val fresh: Boolean,
    val readToday: Boolean,
    val streak: Int,
    val games: Boolean,
    val name: String,
    val mood: String,
) {
    companion object {
        fun of(d: SharedPreferences): NoorState {
            val cal = Calendar.getInstance()
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)
            val fresh = d.getString("w_day", "") == today
            val readToday = d.getString("w_read_day", "") == today
            val streak = if (readToday || fresh) d.getInt("w_streak", 0) else 0
            val games = !d.getBoolean("w_hide_games", false)
            val missed = d.getBoolean("w_missed", false) && !readToday
            val name = (d.getString("w_name", "") ?: "").trim()
            val h = cal.get(Calendar.HOUR_OF_DAY)
            val mood = when {
                readToday -> "happy"
                missed && streak == 0 -> "out"
                h < 12 -> "hello"
                h < 17 -> "waiting"
                h < 21 -> "worried"
                else -> "urgent"
            }
            return NoorState(cal, fresh, readToday, streak, games, name, mood)
        }

        /** "Fajr|05:01,Dhuhr|12:21,..." → "Asr 3:42 PM" (the next one from now; tomorrow's Fajr after Isha). */
        fun nextPrayer(times: String): String {
            if (times.isEmpty()) return ""
            val now = Calendar.getInstance()
            val mins = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val list = times.split(",").mapNotNull {
                val p = it.split("|")
                if (p.size != 2) return@mapNotNull null
                val hm = p[1].split(":")
                if (hm.size != 2) return@mapNotNull null
                Pair(p[0], (hm[0].toIntOrNull() ?: return@mapNotNull null) * 60 + (hm[1].toIntOrNull() ?: 0))
            }
            if (list.isEmpty()) return ""
            val next = list.firstOrNull { it.second > mins } ?: list.first()
            val h = next.second / 60
            val m = next.second % 60
            val h12 = if (h % 12 == 0) 12 else h % 12
            return "${next.first} " + String.format(Locale.US, "%d:%02d %s", h12, m, if (h < 12) "AM" else "PM")
        }
    }
}

/** Small 2×2 widget: the streak, whether today's ayah is done, and the next prayer, on SIO deep blue. */
class NoorWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val st = NoorState.of(widgetData)
        val says = when (st.mood) {
            "happy" -> "Done for today ✓"
            "out" -> "Start again today"
            "worried", "urgent" -> "Today’s ayah is still waiting"
            else -> "Today’s ayah is waiting"
        }
        val prayer = NoorState.nextPrayer(widgetData.getString("w_times", "") ?: "")
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.noor_widget)
            v.setTextViewText(R.id.n_says, says)
            if (st.games) {
                v.setViewVisibility(R.id.n_flame, View.VISIBLE)
                v.setTextViewText(R.id.n_streak, st.streak.toString())
                v.setTextViewText(R.id.n_label, if (st.streak == 1) "day streak" else "day streak")
            } else {
                v.setViewVisibility(R.id.n_flame, View.GONE)
                v.setTextViewText(R.id.n_streak, if (st.readToday) "✓" else "SIO")
                v.setTextViewText(R.id.n_label, "Today’s reading")
            }
            v.setTextViewText(R.id.n_prayer, if (prayer.isEmpty()) "" else "Next: $prayer")
            v.setOnClickPendingIntent(R.id.n_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
