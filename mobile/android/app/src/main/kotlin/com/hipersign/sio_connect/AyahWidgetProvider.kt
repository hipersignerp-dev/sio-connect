package com.hipersign.sio_connect

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** Wide 4×2 widget: today's ayah (Arabic and Malayalam meaning), the streak and the next prayer, on white. */
class AyahWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val st = NoorState.of(widgetData)
        val ref = widgetData.getString("w_ref", "") ?: ""
        val kind = if ((widgetData.getString("w_kind", "") ?: "") == "Hadith") "TODAY’S HADITH" else "TODAY’S AYAH"
        val title = if (st.readToday) "$kind · DONE ✓" else if (ref.isNotEmpty() && st.fresh) "$kind · ${ref.uppercase()}" else kind
        val ar = if (st.fresh) (widgetData.getString("w_ar", "") ?: "") else ""
        val text = if (st.fresh) (widgetData.getString("w_text", "") ?: "") else "Tap to open today’s ayah"
        val prayer = NoorState.nextPrayer(widgetData.getString("w_times", "") ?: "")
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.ayah_widget)
            v.setTextViewText(R.id.w_says, title)
            v.setTextViewText(R.id.w_ar, ar)
            v.setViewVisibility(R.id.w_ar, if (ar.isEmpty()) android.view.View.GONE else android.view.View.VISIBLE)
            v.setTextViewText(R.id.w_text, text)
            val showStreak = st.games && st.streak > 0
            v.setViewVisibility(R.id.w_flame, if (showStreak) android.view.View.VISIBLE else android.view.View.GONE)
            v.setTextViewText(R.id.w_header, if (showStreak) "${st.streak} days" else "")
            v.setTextViewText(R.id.w_prayer, prayer)
            v.setOnClickPendingIntent(R.id.w_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
