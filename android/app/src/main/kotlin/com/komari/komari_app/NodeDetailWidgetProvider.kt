package com.komari.komari_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject

/**
 * Single-node 4x2 detail widget (mirrors the iOS medium widget): rings for
 * 负载/CPU/内存/Swap/磁盘, up/down traffic capsules and three-carrier
 * latency bars. All nodes' payloads are synced as `detail_nodes_json`;
 * tapping the node name (⇄ hint) cycles this widget instance through them
 * locally. The ↻ 刷新 button triggers the Dart interactivity callback
 * (komari://widget-refresh), which re-fetches the server in the background
 * via the same path as the periodic alert worker and re-syncs the widgets,
 * without opening the app. The current index is kept per appWidgetId in
 * the same HomeWidget preferences (Dart never writes those keys).
 */
class NodeDetailWidgetProvider : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action != ACTION_SWITCH && intent.action != ACTION_REFRESH) return
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        val prefs = HomeWidgetPlugin.getData(context)
        val manager = AppWidgetManager.getInstance(context)
        if (intent.action == ACTION_REFRESH) {
            // Immediate feedback, then hand off to the Dart background
            // callback; its widget sync replaces this with fresh data.
            val views = RemoteViews(context.packageName, R.layout.widget_node_detail_v3)
            views.setTextViewText(R.id.tv_detail_updated, "刷新中…")
            manager.partiallyUpdateAppWidget(appWidgetId, views)
            context.sendBroadcast(
                Intent(HOME_WIDGET_BACKGROUND_ACTION).apply {
                    component = ComponentName(
                        context,
                        "es.antonborri.home_widget.HomeWidgetBackgroundReceiver",
                    )
                    data = Uri.parse("komari://widget-refresh")
                },
            )
            return
        }
        val count = parseNodes(prefs).length()
        if (count > 1) {
            val next = (prefs.getInt(indexKey(appWidgetId), 0) + 1) % count
            prefs.edit().putInt(indexKey(appWidgetId), next).apply()
        }
        onUpdate(context, manager, intArrayOf(appWidgetId), prefs)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        val editor = HomeWidgetPlugin.getData(context).edit()
        for (id in appWidgetIds) editor.remove(indexKey(id))
        editor.apply()
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val nodes = parseNodes(widgetData)
        val updated = widgetData.getString("detail_updated", "--:--") ?: "--:--"
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_node_detail_v3)
            val node = if (nodes.length() == 0) {
                null
            } else {
                val index = widgetData.getInt(indexKey(appWidgetId), 0)
                    .mod(nodes.length())
                nodes.optJSONObject(index)
            }
            bind(context, views, node, updated, nodes.length())

            val switchIntent = Intent(context, NodeDetailWidgetProvider::class.java).apply {
                action = ACTION_SWITCH
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                // Unique data URI so instances don't share one PendingIntent.
                data = Uri.parse("komari://widget-switch/$appWidgetId")
            }
            views.setOnClickPendingIntent(
                R.id.layout_detail_name_switch,
                PendingIntent.getBroadcast(
                    context,
                    appWidgetId,
                    switchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            val refreshIntent = Intent(context, NodeDetailWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse("komari://widget-refresh-btn/$appWidgetId")
            }
            views.setOnClickPendingIntent(
                R.id.btn_detail_refresh,
                PendingIntent.getBroadcast(
                    context,
                    appWidgetId,
                    refreshIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            val uuid = node?.optString("uuid") ?: ""
            val uri = if (uuid.isNotEmpty()) {
                Uri.parse("komari://node/$uuid")
            } else {
                Uri.parse("komari://overview")
            }
            views.setOnClickPendingIntent(
                R.id.widget_detail_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    uri,
                ),
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun bind(
        context: Context,
        views: RemoteViews,
        node: JSONObject?,
        updated: String,
        nodeCount: Int,
    ) {
        val online = node?.optBoolean("online", false) ?: false
        views.setTextViewText(
            R.id.tv_detail_name,
            node?.optString("name")?.ifEmpty { "等待同步" } ?: "等待同步",
        )
        views.setTextViewText(R.id.tv_detail_expiry, node?.optString("expiry") ?: "")
        views.setTextColor(
            R.id.tv_detail_status,
            ContextCompat.getColor(
                context,
                if (online) R.color.sao_brand else R.color.sao_danger,
            ),
        )
        views.setTextViewText(R.id.tv_detail_updated, updated)
        views.setViewVisibility(
            R.id.tv_detail_switch_hint,
            if (nodeCount > 1) View.VISIBLE else View.GONE,
        )

        bindRing(context, views, R.id.pb_detail_load, R.id.tv_detail_load,
            node?.optInt("load_pct", 0) ?: 0, node?.optString("load_text") ?: "--")
        bindRing(context, views, R.id.pb_detail_cpu, R.id.tv_detail_cpu,
            node?.optInt("cpu_pct", 0) ?: 0, pctText(node, "cpu_pct", online))
        bindRing(context, views, R.id.pb_detail_ram, R.id.tv_detail_ram,
            node?.optInt("ram_pct", 0) ?: 0, pctText(node, "ram_pct", online))
        bindRing(context, views, R.id.pb_detail_swap, R.id.tv_detail_swap,
            node?.optInt("swap_pct", 0) ?: 0, pctText(node, "swap_pct", online))
        bindRing(context, views, R.id.pb_detail_disk, R.id.tv_detail_disk,
            node?.optInt("disk_pct", 0) ?: 0, pctText(node, "disk_pct", online))

        views.setTextViewText(R.id.tv_detail_up, node?.optString("up") ?: "打开 APP 同步")
        views.setTextViewText(R.id.tv_detail_down, node?.optString("down") ?: "")

        val ping = node?.optJSONArray("ping")
        val nameIds = intArrayOf(
            R.id.tv_detail_ping_name0, R.id.tv_detail_ping_name1,
            R.id.tv_detail_ping_name2,
        )
        val msIds = intArrayOf(
            R.id.tv_detail_ping_ms0, R.id.tv_detail_ping_ms1,
            R.id.tv_detail_ping_ms2,
        )
        val barIds = intArrayOf(
            R.id.pb_detail_ping0, R.id.pb_detail_ping1, R.id.pb_detail_ping2,
        )
        val lossIds = intArrayOf(
            R.id.tv_detail_ping_loss0, R.id.tv_detail_ping_loss1,
            R.id.tv_detail_ping_loss2,
        )
        // iOS-widget layout: three columns, small full task name left +
        // large latency right, 300ms-full-scale bar below, loss line
        // under the bar. Tier colors follow the user's Android scheme
        // (green <200ms, yellow/orange >=200ms, red only for timeout /
        // no data), not the iOS thresholds. The name keeps its fixed
        // per-carrier color (移动 orange, 联通 blue, 电信 pink) so the
        // three carriers stay distinguishable.
        val carrierColorRes = intArrayOf(
            R.color.sao_ping_cm, R.color.sao_ping_cu, R.color.sao_ping_ct,
        )
        // Slot order is fixed by the sync payload: 移动 / 联通 / 电信.
        val slotLabels = arrayOf("移动", "联通", "电信")
        for (i in 0..2) {
            val sample = ping?.optJSONObject(i)
            val ms = sample?.optInt("ms", -1) ?: -1
            val loss = sample?.optDouble("loss", 0.0) ?: 0.0
            val taskName = sample?.optString("name") ?: ""
            val carrierIndex = carrierIndex(taskName, i)
            views.setTextViewText(
                nameIds[i],
                taskName.ifEmpty { slotLabels[i] },
            )
            views.setTextColor(
                nameIds[i],
                ContextCompat.getColor(context, carrierColorRes[carrierIndex]),
            )
            val hasData = online && ms >= 0
            val tierColorRes = when {
                !hasData -> R.color.sao_ping_bad
                ms < 200 -> R.color.sao_ping_good
                else -> R.color.sao_ping_warn
            }
            views.setTextViewText(msIds[i], if (hasData) "${ms}ms" else "--")
            views.setTextColor(
                msIds[i],
                ContextCompat.getColor(context, tierColorRes),
            )
            views.setProgressBar(
                barIds[i], 300, if (hasData) ms.coerceIn(0, 300) else 0, false,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(
                    barIds[i],
                    "setProgressTintList",
                    ColorStateList.valueOf(
                        ContextCompat.getColor(context, tierColorRes),
                    ),
                )
            }
            views.setTextViewText(
                lossIds[i],
                if (online && loss > 0) "丢包 ${formatLoss(loss)}%" else "",
            )
        }
    }

    /**
     * Carrier index (0 移动, 1 联通, 2 电信) derived from a ping task
     * name, mirroring Dart's classifyCarrier: Chinese names and
     * abbreviations (CMCC/CUCC/CTCC, mobile/unicom/telecom, bare
     * cm/cu/ct tokens). Unclassifiable names keep their slot's carrier
     * color. Only used for the name color; the name itself is shown in
     * full (ellipsized by the layout if it overflows its column).
     */
    private fun carrierIndex(taskName: String, slotIndex: Int): Int {
        val lower = taskName.lowercase()
        fun hasToken(token: String) =
            Regex("(^|[^a-z])$token([^a-z]|$)").containsMatchIn(lower)
        return when {
            lower.contains("移动") || lower.contains("cmcc") ||
                lower.contains("mobile") || hasToken("cm") -> 0
            lower.contains("联通") || lower.contains("cucc") ||
                lower.contains("unicom") || hasToken("cu") -> 1
            lower.contains("电信") || lower.contains("ctcc") ||
                lower.contains("telecom") || lower.contains("chinanet") ||
                hasToken("ct") -> 2
            else -> slotIndex
        }
    }

    /** Loss percent with at most one decimal: 2.0 -> "2", 0.5 -> "0.5". */
    private fun formatLoss(loss: Double): String =
        if (loss % 1.0 == 0.0) {
            loss.toInt().toString()
        } else {
            String.format(java.util.Locale.US, "%.1f", loss)
        }

    private fun bindRing(
        context: Context,
        views: RemoteViews,
        barId: Int,
        textId: Int,
        pct: Int,
        text: String,
    ) {
        views.setProgressBar(barId, 100, pct.coerceIn(0, 100), false)
        views.setTextViewText(textId, text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val colorRes = when {
                pct >= 90 -> R.color.sao_danger
                pct >= 75 -> R.color.sao_warning
                else -> R.color.sao_brand
            }
            views.setColorStateList(
                barId,
                "setProgressTintList",
                ColorStateList.valueOf(ContextCompat.getColor(context, colorRes)),
            )
        }
    }

    private fun pctText(node: JSONObject?, key: String, online: Boolean): String =
        if (online && node != null) "${node.optInt(key, 0)}%" else "--"

    private fun parseNodes(prefs: SharedPreferences): JSONArray =
        try {
            JSONArray(prefs.getString("detail_nodes_json", "[]") ?: "[]")
        } catch (e: Exception) {
            JSONArray()
        }

    private fun indexKey(appWidgetId: Int) = "detail_index_$appWidgetId"

    companion object {
        const val ACTION_SWITCH = "com.komari.komari_app.action.SWITCH_DETAIL_NODE"
        const val ACTION_REFRESH = "com.komari.komari_app.action.REFRESH_DETAIL_NODE"

        // home_widget's background-interactivity broadcast (see
        // HomeWidgetBackgroundIntent in the plugin).
        private const val HOME_WIDGET_BACKGROUND_ACTION =
            "es.antonborri.home_widget.action.BACKGROUND"

        /** Component used when refreshing every instance of this widget. */
        fun component(context: Context) =
            ComponentName(context, NodeDetailWidgetProvider::class.java)
    }
}
