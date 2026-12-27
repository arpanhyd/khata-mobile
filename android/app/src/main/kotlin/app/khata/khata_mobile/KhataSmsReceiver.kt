// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

class KhataSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        if (!AutoExpenseInbox.isSmsEnabled(context)) return

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        // Group multipart SMS messages by originating address
        val grouped = LinkedHashMap<String, StringBuilder>()
        var latestTimestamp = System.currentTimeMillis()
        for (sms in messages) {
            val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: "SMS"
            val body = sms.displayMessageBody ?: sms.messageBody ?: ""
            if (sms.timestampMillis > 0) {
                latestTimestamp = sms.timestampMillis
            }
            val buf = grouped.getOrPut(sender) { StringBuilder() }
            buf.append(body)
        }

        for ((sender, buf) in grouped) {
            val fullBody = buf.toString().trim()
            if (fullBody.isNotEmpty()) {
                AutoExpenseInbox.enqueueOrEmit(
                    context = context,
                    channel = "sms",
                    sender = sender,
                    body = fullBody,
                    receivedAtMs = latestTimestamp,
                )
            }
        }
    }
}
