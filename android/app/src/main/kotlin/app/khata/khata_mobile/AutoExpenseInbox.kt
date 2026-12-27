// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

object AutoExpenseInbox {
    private const val PREFS_NAME = "khata_auto_inbox"
    private const val KEY_PENDING = "pending_events_json"
    private const val KEY_SMS_ENABLED = "sms_enabled"
    private const val KEY_NOTIF_ENABLED = "notif_enabled"
    private const val MAX_PENDING = 100

    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    var liveListener: ((Map<String, Any>) -> Unit)? = null

    fun setConfig(context: Context, smsEnabled: Boolean, notifEnabled: Boolean) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_SMS_ENABLED, smsEnabled)
            .putBoolean(KEY_NOTIF_ENABLED, notifEnabled)
            .apply()
    }

    fun isSmsEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_SMS_ENABLED, false)

    fun isNotifEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_NOTIF_ENABLED, false)

    @Synchronized
    fun enqueueOrEmit(
        context: Context,
        channel: String,
        sender: String,
        body: String,
        receivedAtMs: Long,
    ) {
        val cleanBody = body.trim()
        if (cleanBody.length < 6 || !cleanBody.any { it.isDigit() }) return

        val id = UUID.randomUUID().toString()
        val payloadMap = mapOf<String, Any>(
            "id" to id,
            "channel" to channel,
            "sender" to sender.trim(),
            "body" to cleanBody,
            "receivedAtMs" to receivedAtMs,
        )

        val listener = liveListener
        if (listener != null) {
            mainHandler.post { listener.invoke(payloadMap) }
            return
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING, "[]") ?: "[]"
        val arr = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }

        val obj = JSONObject()
        obj.put("id", id)
        obj.put("channel", channel)
        obj.put("sender", sender.trim())
        obj.put("body", cleanBody)
        obj.put("receivedAtMs", receivedAtMs)
        arr.put(obj)

        // Trim oldest if queue exceeds MAX_PENDING
        val trimmed = if (arr.length() > MAX_PENDING) {
            val next = JSONArray()
            for (i in (arr.length() - MAX_PENDING) until arr.length()) {
                next.put(arr.get(i))
            }
            next
        } else {
            arr
        }

        prefs.edit().putString(KEY_PENDING, trimmed.toString()).apply()
        KhataNotifier.notifyBackgroundAutoCapture(context, cleanBody)
    }

    @Synchronized
    fun pendingCount(context: Context): Int {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PENDING, "[]") ?: "[]"
        return try {
            JSONArray(raw).length()
        } catch (_: Exception) {
            0
        }
    }

    @Synchronized
    fun drainPending(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING, "[]") ?: "[]"
        prefs.edit().putString(KEY_PENDING, "[]").apply()

        val result = mutableListOf<Map<String, Any>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                result.add(
                    mapOf(
                        "id" to obj.optString("id"),
                        "channel" to obj.optString("channel"),
                        "sender" to obj.optString("sender"),
                        "body" to obj.optString("body"),
                        "receivedAtMs" to obj.optLong("receivedAtMs"),
                    ),
                )
            }
        } catch (_: Exception) {
        }
        return result
    }
}
