// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class KhataDailyReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_DAILY_CHECK = "app.khata.khata_mobile.ACTION_DAILY_CHECK"
        private const val RELEASES_API =
            "https://api.github.com/repos/arpanhyd/khata-mobile/releases/latest"
        private const val UPDATE_NOTIF_ID = 9001
        private const val RECAP_NOTIF_ID = 9002
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED) {
            if (KhataNotifier.isUpdatesEnabled(context) ||
                KhataNotifier.isDailyRecapEnabled(context)
            ) {
                KhataNotifier.scheduleDailyCheck(context)
            }
            return
        }

        if (action != ACTION_DAILY_CHECK) return

        // 1. Daily 9 PM IST recap notification
        if (KhataNotifier.isDailyRecapEnabled(context)) {
            val (savedDayKey, totalText, count) = KhataNotifier.getTodaySnapshot(context)
            val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("Asia/Kolkata")
            }
            val todayKey = sdf.format(Date())
            if (savedDayKey == todayKey && count > 0) {
                KhataNotifier.showNotification(
                    context = context,
                    channelId = KhataNotifier.CHANNEL_ALERTS,
                    notificationId = RECAP_NOTIF_ID,
                    title = "Today's Khata: $totalText",
                    body = "$count expense${if (count == 1) "" else "s"} logged today. Tap to review.",
                )
            }
        }

        // 2. Background GitHub Release check for new Khata APK updates
        if (KhataNotifier.isUpdatesEnabled(context)) {
            val pending = goAsync()
            Thread {
                try {
                    checkGitHubReleaseInBackground(context)
                } finally {
                    pending.finish()
                }
            }.start()
        }
    }

    private fun checkGitHubReleaseInBackground(context: Context) {
        var conn: HttpURLConnection? = null
        try {
            val url = URL(RELEASES_API)
            conn = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 5000
                readTimeout = 5000
                setRequestProperty("Accept", "application/vnd.github+json")
                setRequestProperty("User-Agent", "KhataMobile-Notifier")
            }
            if (conn.responseCode !in 200..299) return
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val json = JSONObject(body)
            val tag = json.optString("tag_name").trim()
            if (tag.isEmpty()) return

            val installed = KhataNotifier.getInstalledVersion(context)
            if (compareSemVer(tag, installed) <= 0) return
            if (tag == KhataNotifier.getLastNotifiedTag(context)) return

            var targetUrl = json.optString("html_url").trim()
            val assets = json.optJSONArray("assets")
            if (assets != null) {
                for (i in 0 until assets.length()) {
                    val asset = assets.optJSONObject(i) ?: continue
                    val name = asset.optString("name")
                    if (name.endsWith(".apk", ignoreCase = true)) {
                        val dl = asset.optString("browser_download_url").trim()
                        if (dl.isNotEmpty()) {
                            targetUrl = dl
                            break
                        }
                    }
                }
            }

            val shown = KhataNotifier.showNotification(
                context = context,
                channelId = KhataNotifier.CHANNEL_UPDATES,
                notificationId = UPDATE_NOTIF_ID,
                title = "Khata $tag is ready to install",
                body = "Tap to download the latest signed APK update.",
                actionUrl = targetUrl.ifEmpty { null },
            )
            if (shown) {
                KhataNotifier.setLastNotifiedTag(context, tag)
            }
        } catch (_: Exception) {
        } finally {
            conn?.disconnect()
        }
    }

    private fun compareSemVer(a: String, b: String): Int {
        val pa = parseParts(a)
        val pb = parseParts(b)
        for (i in 0 until 3) {
            if (pa[i] != pb[i]) return pa[i].compareTo(pb[i])
        }
        return 0
    }

    private fun parseParts(raw: String): IntArray {
        val cleaned = raw.trim()
            .removePrefix("v")
            .removePrefix("V")
            .substringBefore('+')
            .substringBefore('-')
        val segs = cleaned.split('.')
        return IntArray(3) { i ->
            segs.getOrNull(i)?.replace(Regex("[^0-9]"), "")?.toIntOrNull() ?: 0
        }
    }
}
