package com.teknurpayapp.woosat

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.text.format.DateUtils
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.DecimalFormat

/**
 * Quick Afghan Recharge home widget: balance and last recharge.
 * Data comes from the home_widget preferences written by the app and the
 * popup (keys `qr_*`, see lib/quick_recharge/qr_store.dart). Every tap opens
 * [QuickRechargeActivity].
 */
class QuickRechargeWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = render(context, widgetData)
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views)
        // A widget is on the home screen: get the popup engine ready so the
        // next tap opens instantly, and while the last recharge is still
        // open, ask it to check the order history (Pending -> Success/Rejected).
        if (needsSync(widgetData)) QuickRechargeEngine.sync(context)
        else QuickRechargeEngine.prewarm(context)
    }

    /** Last recharge not confirmed/rejected yet, not checked in the last minute. */
    private fun needsSync(p: SharedPreferences): Boolean {
        if (p.getString("qr_last_number", "").isNullOrBlank()) return false
        if (p.getString("qr_last_final", "") == "1") return false
        val now = System.currentTimeMillis()
        val last = p.getString("qr_last_time", "")?.toLongOrNull() ?: return false
        if (now - last > 3 * DateUtils.DAY_IN_MILLIS) return false // stop after 3 days
        val synced = p.getString("qr_sync_time", "")?.toLongOrNull() ?: 0L
        return now - synced > DateUtils.MINUTE_IN_MILLIS
    }

    private fun render(context: Context, p: SharedPreferences): RemoteViews {
        fun s(key: String, fallback: String = ""): String =
            p.getString(key, null)?.takeIf { it.isNotBlank() } ?: fallback
        fun label(key: String, fallback: String) = s("qr_l_$key", fallback)

        val v = RemoteViews(context.packageName, R.layout.qr_widget)
        // Theme (generated table: tool/qr_themes_gen.py)
        val look = QuickRechargeThemes.get(p.getString("qr_theme", null))
        val lightText = look.lightText
        val currency = s("qr_currency", "AFN")

        v.setInt(R.id.qr_root, "setBackgroundResource", look.bg)
        if (look.image != 0) {
            v.setImageViewResource(R.id.qr_bg_image, look.image)
            v.setViewVisibility(R.id.qr_bg_image, View.VISIBLE)
        } else {
            v.setViewVisibility(R.id.qr_bg_image, View.GONE)
        }
        v.setViewVisibility(R.id.qr_gloss, if (look.gloss) View.VISIBLE else View.GONE)
        v.setTextColor(R.id.qr_balance, look.text)
        v.setTextColor(R.id.qr_last, look.muted)
        v.setTextColor(R.id.qr_result_detail, look.muted)

        // Balance (main text)
        val balance = s("qr_balance")
        v.setTextViewText(
            R.id.qr_balance,
            if (balance.isNotEmpty()) "${formatAmount(balance)} $currency" else "— $currency",
        )

        // Last recharge with a coloured status, under the balance
        val number = s("qr_last_number")
        val amount = s("qr_last_amount")
        val status = s("qr_last_status")
        val statusStyle = when (status) {
            "success" -> 0xFF16A34A.toInt() to label("success", "Success")
            "pending" -> 0xFFD97706.toInt() to label("pending", "Pending")
            "processing" -> 0xFF2563EB.toInt() to label("processing", "Under Process")
            "failed" -> 0xFFDC2626.toInt() to label("failed", "Failed")
            "rejected" -> 0xFFDC2626.toInt() to label("rejected", "Rejected")
            else -> null
        }
        if (number.isNotEmpty()) {
            val line = SpannableStringBuilder("${pretty(number)} · $amount")
            if (statusStyle != null) {
                line.append("  ")
                val start = line.length
                line.append("● ${statusStyle.second}")
                val color = if (lightText) look.text else statusStyle.first
                line.setSpan(ForegroundColorSpan(color), start, line.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                line.setSpan(StyleSpan(Typeface.BOLD), start, line.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            v.setTextViewText(R.id.qr_last, line)
            v.setViewVisibility(R.id.qr_last, View.VISIBLE)
        } else {
            v.setTextViewText(R.id.qr_last, label("balance", "Balance"))
            v.setViewVisibility(R.id.qr_last, View.VISIBLE)
        }

        // Result row for a few seconds after a recharge, otherwise the idle row.
        val stateTime = s("qr_state_time").toLongOrNull() ?: 0L
        val showResult = s("qr_state") == "result" && statusStyle != null &&
            System.currentTimeMillis() - stateTime < RESULT_MS
        if (showResult) {
            val (badge, symbol, title) = when (status) {
                "success" -> Triple(R.drawable.qr_badge_success, "✓", label("r_success", "Recharge successful"))
                "pending" -> Triple(R.drawable.qr_badge_pending, "!", label("r_pending", "Recharge is pending"))
                "processing" -> Triple(R.drawable.qr_badge_pending, "!", label("processing", "Under Process"))
                else -> Triple(R.drawable.qr_badge_failed, "✕", label("r_failed", "Recharge failed"))
            }
            v.setInt(R.id.qr_badge, "setBackgroundResource", badge)
            v.setTextViewText(R.id.qr_badge, symbol)
            v.setTextViewText(R.id.qr_result_title, title)
            v.setTextColor(R.id.qr_result_title, if (lightText) look.text else statusStyle!!.first)
            v.setTextViewText(
                R.id.qr_result_detail,
                listOf(pretty(number), "$amount $currency")
                    .filter { it.isNotBlank() }.joinToString(" · "),
            )
            v.setViewVisibility(R.id.qr_result_row, View.VISIBLE)
            v.setViewVisibility(R.id.qr_idle_row, View.GONE)
        } else {
            v.setViewVisibility(R.id.qr_result_row, View.GONE)
            v.setViewVisibility(R.id.qr_idle_row, View.VISIBLE)
        }

        // Any tap opens the popup.
        val intent = Intent(context, QuickRechargeActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        val open = PendingIntent.getActivity(
            context, REQUEST_OPEN, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        v.setOnClickPendingIntent(R.id.qr_root, open)
        return v
    }

    private fun pretty(digits: String): String =
        if (digits.length == 10) "${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}"
        else digits

    private fun formatAmount(raw: String): String =
        raw.toDoubleOrNull()?.let { DecimalFormat("#,##0.##").format(it) } ?: raw

    companion object {
        private const val REQUEST_OPEN = 7301
        private const val RESULT_MS = 4000L
    }
}
