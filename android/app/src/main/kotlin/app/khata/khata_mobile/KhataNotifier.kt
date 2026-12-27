// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.util.Calendar
import java.util.TimeZone

object KhataNotifier {
    const val CHANNEL_UPDATES = "khata_updates"
    const val CHANNEL_AUTO_EXPENSES = "khata_auto_expenses"
    const val CHANNEL_ALERTS = "khata_alerts"

    private const val PREFS_NAME = "khata_notifications_prefs"
    private const val KEY_UPDATES_ENABLED = "updates_enabled"
    private const val KEY_BUDGETS_ENABLED = "budgets_enabled"
    private const val KEY_AUTO_LOG_ENABLED = "auto_log_enabled"
    private const val KEY_DAILY_RECAP_ENABLED = "daily_recap_enabled"
    private const val KEY_INSTALLED_VERSION = "installed_version"
    private const val KEY_LAST_NOTIFIED_TAG = "last_notified_tag"
    private const val KEY_TODAY_DAY_KEY = "today_day_key"
    private const val KEY_TODAY_TOTAL_TEXT = "today_total_text"
    private const val KEY_TODAY_COUNT = "today_count"

    private const val DAILY_ALARM_REQUEST_CODE = 5109

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val updates = NotificationChannel(
            CHANNEL_UPDATES,
            "App Updates",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Alerts when a new Khata APK update is ready on GitHub Releases"
        }

        val autoExpenses = NotificationChannel(
            CHANNEL_AUTO_EXPENSES,
            "Auto-Tracked Spends",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Instant confirmation when a bank SMS or UPI spend is captured"
        }

        val alerts = NotificationChannel(
            CHANNEL_ALERTS,
            "Budget & Daily Alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "80%/100% budget warnings and calm 9 PM IST daily recaps"
        }

        nm.createNotificationChannels(listOf(updates, autoExpenses, alerts))
    }

    fun hasPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun getStatusMap(context: Context): Map<String, Any> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return mapOf(
            "hasPermission" to hasPermission(context),
            "updatesEnabled" to prefs.getBoolean(KEY_UPDATES_ENABLED, true),
            "budgetsEnabled" to prefs.getBoolean(KEY_BUDGETS_ENABLED, true),
            "autoLogNotifEnabled" to prefs.getBoolean(KEY_AUTO_LOG_ENABLED, true),
            "dailyRecapEnabled" to prefs.getBoolean(KEY_DAILY_RECAP_ENABLED, true),
        )
    }

    fun setConfig(
        context: Context,
        updatesEnabled: Boolean,
        budgetsEnabled: Boolean,
        autoLogNotifEnabled: Boolean,
        dailyRecapEnabled: Boolean,
        installedVersion: String,
    ) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_UPDATES_ENABLED, updatesEnabled)
            .putBoolean(KEY_BUDGETS_ENABLED, budgetsEnabled)
            .putBoolean(KEY_AUTO_LOG_ENABLED, autoLogNotifEnabled)
            .putBoolean(KEY_DAILY_RECAP_ENABLED, dailyRecapEnabled)
            .putString(KEY_INSTALLED_VERSION, installedVersion)
            .apply()

        if (updatesEnabled || dailyRecapEnabled) {
            scheduleDailyCheck(context)
        } else {
            cancelDailyCheck(context)
        }
    }

    fun updateDailySnapshot(
        context: Context,
        dayKey: String,
        totalText: String,
        count: Int,
    ) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_TODAY_DAY_KEY, dayKey)
            .putString(KEY_TODAY_TOTAL_TEXT, totalText)
            .putInt(KEY_TODAY_COUNT, count)
            .apply()
    }

    fun isUpdatesEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_UPDATES_ENABLED, true)

    fun isAutoLogEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_AUTO_LOG_ENABLED, true)

    fun isDailyRecapEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_DAILY_RECAP_ENABLED, true)

    fun getInstalledVersion(context: Context): String =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_INSTALLED_VERSION, "1.3.0") ?: "1.3.0"

    fun getLastNotifiedTag(context: Context): String =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_LAST_NOTIFIED_TAG, "") ?: ""

    fun setLastNotifiedTag(context: Context, tag: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LAST_NOTIFIED_TAG, tag)
            .apply()
    }

    fun getTodaySnapshot(context: Context): Triple<String, String, Int> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return Triple(
            prefs.getString(KEY_TODAY_DAY_KEY, "") ?: "",
            prefs.getString(KEY_TODAY_TOTAL_TEXT, "₹0") ?: "₹0",
            prefs.getInt(KEY_TODAY_COUNT, 0),
        )
    }

    fun showNotification(
        context: Context,
        channelId: String,
        notificationId: Int,
        title: String,
        body: String,
        actionUrl: String? = null,
    ): Boolean {
        if (!hasPermission(context)) return false
        ensureChannels(context)

        val launchIntent = if (!actionUrl.isNullOrBlank()) {
            Intent(Intent.ACTION_VIEW, Uri.parse(actionUrl)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
        }

        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            notificationId,
            launchIntent,
            pendingFlags,
        )

        val priority = if (channelId == CHANNEL_UPDATES || channelId == CHANNEL_ALERTS) {
            NotificationCompat.PRIORITY_HIGH
        } else {
            NotificationCompat.PRIORITY_DEFAULT
        }

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.khata_splash_logo)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(priority)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)

        if (ActivityCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU
        ) {
            NotificationManagerCompat.from(context).notify(notificationId, builder.build())
            return true
        }
        return false
    }

    fun scheduleDailyCheck(context: Context) {
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, KhataDailyReceiver::class.java).apply {
            action = KhataDailyReceiver.ACTION_DAILY_CHECK
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pi = PendingIntent.getBroadcast(
            context,
            DAILY_ALARM_REQUEST_CODE,
            intent,
            flags,
        )

        // Target ~9:00 PM Asia/Kolkata daily
        val ist = TimeZone.getTimeZone("Asia/Kolkata")
        val cal = Calendar.getInstance(ist).apply {
            set(Calendar.HOUR_OF_DAY, 21)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        alarmManager.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            cal.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pi,
        )
    }

    fun cancelDailyCheck(context: Context) {
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, KhataDailyReceiver::class.java).apply {
            action = KhataDailyReceiver.ACTION_DAILY_CHECK
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE
        }
        val pi = PendingIntent.getBroadcast(
            context,
            DAILY_ALARM_REQUEST_CODE,
            intent,
            flags,
        )
        if (pi != null) {
            alarmManager.cancel(pi)
        }
    }

    /**
     * Lightweight heuristic used ONLY when an SMS/notification arrives while the app
     * is completely closed so users get instant confirmation in the shade.
     */
    fun notifyBackgroundAutoCapture(context: Context, body: String) {
        if (!isAutoLogEnabled(context) || !hasPermission(context)) return
        val lower = body.lowercase()
        val ignored = listOf(
            "otp",
            "verification code",
            "do not share",
            "failed",
            "declined",
            "reversed",
            "requested",
            "due on",
            "available balance",
        )
        if (ignored.any { lower.contains(it) }) return
        if (!Regex("\\b(debited|spent|paid|sent|withdrawn|deducted)\\b").containsMatchIn(lower)) {
            return
        }
        val amtMatch = Regex("(?:rs\\.?|inr|₹)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)")
            .find(lower) ?: return
        val amt = amtMatch.groupValues[1]
        showNotification(
            context = context,
            channelId = CHANNEL_AUTO_EXPENSES,
            notificationId = (System.currentTimeMillis() and 0xFFFFFF).toInt(),
            title = "Captured ₹$amt spend",
            body = "Tap to view in Khata & assign to Me, Family, or a Trip.",
        )
    }
}
