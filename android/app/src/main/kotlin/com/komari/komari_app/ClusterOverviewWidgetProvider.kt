package com.komari.komari_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * 4x2 SAO-styled home-screen widget.
 *
 * Default mode shows two nodes at once, one row each, with their
 * 电信/联通/移动 (three-carrier) latency. The legacy cluster overview
 * (online count, average CPU, total speed) remains available and can be
 * selected in the app's widget settings (`cluster_mode`).
 */
class ClusterOverviewWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_cluster_overview).apply {
                val title = widgetData.getString("cluster_title", "Komari Monitor") ?: "Komari Monitor"
                val online = widgetData.getString("cluster_online", "-- / -- 在线") ?: "-- / -- 在线"
                val offlineCount = widgetData.getInt("cluster_offline_count", 0)
                val cpu = widgetData.getString("cluster_cpu", "0.0%") ?: "0.0%"
                val cpuInt = widgetData.getInt("cluster_cpu_int", 0)
                val speed = widgetData.getString("cluster_speed", "↑ 0B/s  ↓ 0B/s") ?: "↑ 0B/s  ↓ 0B/s"
                val expiry = widgetData.getString("cluster_expiry", "等待同步") ?: "等待同步"
                val updated = widgetData.getString("cluster_updated", "点击打开") ?: "点击打开"
                val latencyMode = widgetData.getString("cluster_mode", "dualLatency") != "overview"
                val latencyHint =
                    widgetData.getString("cluster_latency_hint", "三网延迟") ?: "三网延迟"

                setTextViewText(R.id.tv_cluster_title, title)
                setTextViewText(R.id.tv_cluster_online, online)
                setTextViewText(R.id.tv_cluster_cpu, cpu)
                setProgressBar(R.id.pb_cluster_cpu, 100, cpuInt, false)
                setTextViewText(R.id.tv_cluster_speed, speed)
                setTextViewText(
                    R.id.tv_cluster_expiry,
                    if (latencyMode) latencyHint else expiry,
                )
                setTextViewText(R.id.tv_cluster_updated, updated)

                setViewVisibility(
                    R.id.ll_latency_body,
                    if (latencyMode) View.VISIBLE else View.GONE,
                )
                setViewVisibility(
                    R.id.ll_overview_body,
                    if (latencyMode) View.GONE else View.VISIBLE,
                )

                val badgeColor = ContextCompat.getColor(
                    context,
                    if (offlineCount > 0) R.color.sao_danger else R.color.sao_brand,
                )
                setTextColor(R.id.tv_cluster_online, badgeColor)

                bindLatencyRow(
                    context,
                    widgetData,
                    slot = 1,
                    dotId = R.id.tv_n1_dot,
                    nameId = R.id.tv_n1_name,
                    carrierIds = intArrayOf(R.id.tv_n1_ct, R.id.tv_n1_cu, R.id.tv_n1_cm),
                    barIds = intArrayOf(R.id.pb_n1_ct, R.id.pb_n1_cu, R.id.pb_n1_cm),
                )
                bindLatencyRow(
                    context,
                    widgetData,
                    slot = 2,
                    dotId = R.id.tv_n2_dot,
                    nameId = R.id.tv_n2_name,
                    carrierIds = intArrayOf(R.id.tv_n2_ct, R.id.tv_n2_cu, R.id.tv_n2_cm),
                    barIds = intArrayOf(R.id.pb_n2_ct, R.id.pb_n2_cu, R.id.pb_n2_cm),
                )

                val openIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("komari://overview"),
                )
                setOnClickPendingIntent(R.id.widget_cluster_root, openIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun RemoteViews.bindLatencyRow(
        context: Context,
        widgetData: SharedPreferences,
        slot: Int,
        dotId: Int,
        nameId: Int,
        carrierIds: IntArray,
        barIds: IntArray,
    ) {
        val prefix = "cluster_n$slot"
        val online = widgetData.getBoolean("${prefix}_online", false)
        val name = widgetData.getString("${prefix}_name", "等待同步") ?: "等待同步"

        setTextViewText(nameId, name)
        setTextColor(
            nameId,
            ContextCompat.getColor(
                context,
                if (online) R.color.sao_text_primary else R.color.sao_text_muted,
            ),
        )
        setTextColor(
            dotId,
            ContextCompat.getColor(
                context,
                if (online) R.color.sao_brand else R.color.sao_danger,
            ),
        )

        val carriers = arrayOf("ct", "cu", "cm")
        for (i in carriers.indices) {
            val key = "${prefix}_${carriers[i]}"
            val text = widgetData.getString(key, "--") ?: "--"
            val ms = widgetData.getInt("${key}_ms", -1)
            setTextViewText(carrierIds[i], text)
            // Same severity scale as the iOS widget's LatencyRow:
            // green < 100ms, orange < 200ms, red above; bar fills to 300ms.
            val colorRes = when {
                !online || ms < 0 -> R.color.sao_text_muted
                ms < 100 -> R.color.sao_brand
                ms < 200 -> R.color.sao_warning
                else -> R.color.sao_danger
            }
            val color = ContextCompat.getColor(context, colorRes)
            setTextColor(carrierIds[i], color)
            setProgressBar(
                barIds[i],
                300,
                if (online && ms > 0) minOf(ms, 300) else 0,
                false,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setColorStateList(
                    barIds[i],
                    "setProgressTintList",
                    ColorStateList.valueOf(color),
                )
            }
        }
    }
}
