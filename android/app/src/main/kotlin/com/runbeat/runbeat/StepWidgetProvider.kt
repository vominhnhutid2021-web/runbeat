package com.runbeat.runbeat

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Widget màn hình chính "Bước chân RunBeat":
 * vòng tiến độ mục tiêu bước + số bước hôm nay.
 * Bản rộng (≥ 4 ô) có thêm km tháng này, chuỗi ngày và nút "Chạy".
 *
 * Số liệu do app (Dart) gửi sang qua kênh "runbeat/widget" và được lưu trong
 * SharedPreferences riêng, nên widget vẫn hiện được khi app đã tắt.
 */
class StepWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) updateOne(context, manager, id)
    }

    // Người dùng kéo giãn / thu nhỏ widget → đổi bố cục nhỏ ↔ rộng
    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, newOptions: Bundle
    ) {
        updateOne(context, manager, id)
    }

    companion object {
        private const val PREFS = "runbeat_widget"
        const val EXTRA_TAB = "open_tab"

        /** Lưu số liệu app gửi sang rồi vẽ lại mọi widget. */
        fun save(context: Context, data: Map<*, *>) {
            fun int(key: String) = (data[key] as? Number)?.toInt() ?: 0
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putInt("steps", int("steps"))
                .putInt("goal", int("goal"))
                .putInt("streak", int("streak"))
                .putString("monthKm", data["monthKm"] as? String ?: "0")
                .putString("date", data["date"] as? String)
                .putString("updated", data["updated"] as? String)
                .apply()
            refreshAll(context)
        }

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, StepWidgetProvider::class.java)
            )
            for (id in ids) updateOne(context, manager, id)
        }

        private fun updateOne(context: Context, manager: AppWidgetManager, id: Int) {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            // Số liệu của hôm trước → sang ngày mới thì về 0
            val isToday = p.getString("date", null) == today
            val steps = if (isToday) p.getInt("steps", 0) else 0
            val goal = p.getInt("goal", 10000).coerceAtLeast(1)
            val percent = (steps * 100L / goal).toInt()

            val minWidth = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            val wide = minWidth >= 200

            val v = RemoteViews(
                context.packageName,
                if (wide) R.layout.widget_steps_wide else R.layout.widget_steps_small
            )
            v.setProgressBar(R.id.ring, 100, percent.coerceAtMost(100), false)
            v.setTextViewText(R.id.steps, fmt(steps))
            v.setTextViewText(R.id.goal, "/ ${fmt(goal)}")

            if (wide) {
                v.setTextViewText(
                    R.id.status,
                    if (steps >= goal) "Đạt mục tiêu! 🎉" else "Còn ${fmt(goal - steps)} bước"
                )
                v.setTextViewText(R.id.month, "🏃 ${p.getString("monthKm", "0")} km tháng này")
                v.setTextViewText(R.id.streak, "🔥 Chuỗi ${p.getInt("streak", 0)} ngày")
                val updated = p.getString("updated", null)
                v.setTextViewText(
                    R.id.updated,
                    if (isToday && updated != null) "Cập nhật $updated" else "Mở app để cập nhật"
                )
                v.setOnClickPendingIntent(R.id.btn_run, openApp(context, 1))
            } else {
                v.setTextViewText(R.id.percent, "$percent% mục tiêu")
            }
            v.setOnClickPendingIntent(R.id.root, openApp(context, 0))
            manager.updateAppWidget(id, v)
        }

        /** 8432 → "8.432" */
        private fun fmt(n: Int) = String.format(Locale.US, "%,d", n).replace(',', '.')

        /** Mở app ở tab [tab] (0 = Trang chủ, 1 = Chạy). */
        private fun openApp(context: Context, tab: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(EXTRA_TAB, tab)
            }
            return PendingIntent.getActivity(
                context, 300 + tab, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
