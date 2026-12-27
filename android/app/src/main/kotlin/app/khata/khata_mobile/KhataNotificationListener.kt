// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class KhataNotificationListener : NotificationListenerService() {
    companion object {
        private val allowedPackages = setOf(
            // Messaging / SMS apps
            "com.google.android.apps.messaging",
            "com.samsung.android.messaging",
            "com.android.mms",
            "com.oneplus.mms",
            "com.miui.sms",
            "com.coloros.mms",
            // UPI & Payment apps
            "com.google.android.apps.nbu.paisa.user", // GPay India
            "com.phonepe.app",
            "net.one97.paytm",
            "in.org.npci.upiapp", // BHIM
            "in.amazon.mShop.android.shopping",
            "com.dreamplug.androidapp", // CRED
            "com.whatsapp", // Bank alerts via WhatsApp (optional messages containing debits)
            "com.whatsapp.w4b",
            // Major Indian bank apps
            "com.snapwork.hdfc",
            "com.csam.icici.bank.imobile",
            "com.sbi.lotusintouch",
            "com.sbi.SBIFreedomPlus",
            "com.axis.mobile",
            "com.msf.kbank.mobile",
        )

        private fun isSupportedPackage(pkg: String): Boolean {
            if (pkg in allowedPackages) return true
            val lower = pkg.lowercase()
            return lower.contains("messaging") ||
                lower.contains(".mms") ||
                lower.contains(".sms")
        }
    }

    private var lastKey: String = ""
    private var lastTimeMs: Long = 0

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        if (!AutoExpenseInbox.isNotifEnabled(this)) return

        val pkg = sbn.packageName ?: return
        if (pkg == packageName) return
        if (!isSupportedPackage(pkg)) return

        val notification = sbn.notification ?: return
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val bestBody = if (bigText.length >= text.length) bigText else text
        val combined = when {
            title.isNotEmpty() && bestBody.isNotEmpty() -> "$title — $bestBody"
            bestBody.isNotEmpty() -> bestBody
            title.isNotEmpty() -> title
            else -> ""
        }
        if (combined.length < 6) return

        // Suppress duplicate immediate re-posts of the exact same notification
        val now = System.currentTimeMillis()
        val dedupKey = "$pkg|$combined"
        if (dedupKey == lastKey && (now - lastTimeMs) < 5000) return
        lastKey = dedupKey
        lastTimeMs = now

        AutoExpenseInbox.enqueueOrEmit(
            context = this,
            channel = "notification",
            sender = if (title.isNotEmpty()) title else pkg,
            body = combined,
            receivedAtMs = if (sbn.postTime > 0) sbn.postTime else now,
        )
    }
}
