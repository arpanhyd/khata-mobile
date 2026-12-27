// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

package app.khata.khata_mobile

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "app.khata.khata_mobile/auto_capture"
        private const val EVENT_CHANNEL = "app.khata.khata_mobile/auto_capture_stream"
        private const val NOTIF_CHANNEL = "app.khata.khata_mobile/notifications"
        private const val SMS_PERMISSION_REQUEST_CODE = 4207
        private const val NOTIF_PERMISSION_REQUEST_CODE = 4208
    }

    private var pendingSmsPermissionResult: MethodChannel.Result? = null
    private var pendingNotifPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        KhataNotifier.ensureChannels(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> {
                        result.success(
                            mapOf(
                                "hasSmsPermission" to hasSmsPermission(),
                                "hasNotificationAccess" to hasNotificationAccess(),
                                "smsEnabled" to AutoExpenseInbox.isSmsEnabled(this),
                                "notifEnabled" to AutoExpenseInbox.isNotifEnabled(this),
                                "pendingCount" to AutoExpenseInbox.pendingCount(this),
                            ),
                        )
                    }

                    "setConfig" -> {
                        val smsEnabled = call.argument<Boolean>("smsEnabled") ?: false
                        val notifEnabled = call.argument<Boolean>("notifEnabled") ?: false
                        AutoExpenseInbox.setConfig(this, smsEnabled, notifEnabled)
                        result.success(true)
                    }

                    "requestSmsPermission" -> {
                        if (hasSmsPermission()) {
                            result.success(true)
                        } else {
                            pendingSmsPermissionResult?.success(false)
                            pendingSmsPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(
                                    Manifest.permission.RECEIVE_SMS,
                                    Manifest.permission.READ_SMS,
                                ),
                                SMS_PERMISSION_REQUEST_CODE,
                            )
                        }
                    }

                    "openNotificationAccessSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "openAppInfoSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "drainPendingEvents" -> {
                        result.success(AutoExpenseInbox.drainPending(this))
                    }

                    "scanRecentSms" -> {
                        val days = call.argument<Int>("days") ?: 7
                        result.success(readRecentSms(days))
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(KhataNotifier.getStatusMap(this))

                    "requestPermission" -> {
                        if (KhataNotifier.hasPermission(this)) {
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pendingNotifPermissionResult?.success(false)
                            pendingNotifPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                NOTIF_PERMISSION_REQUEST_CODE,
                            )
                        } else {
                            result.success(true)
                        }
                    }

                    "setConfig" -> {
                        KhataNotifier.setConfig(
                            context = this,
                            updatesEnabled = call.argument<Boolean>("updatesEnabled") ?: true,
                            budgetsEnabled = call.argument<Boolean>("budgetsEnabled") ?: true,
                            autoLogNotifEnabled =
                                call.argument<Boolean>("autoLogNotifEnabled") ?: true,
                            dailyRecapEnabled =
                                call.argument<Boolean>("dailyRecapEnabled") ?: true,
                            installedVersion =
                                call.argument<String>("installedVersion") ?: "1.3.0",
                        )
                        result.success(true)
                    }

                    "showLocalNotification" -> {
                        val channelId = call.argument<String>("channelId")
                            ?: KhataNotifier.CHANNEL_ALERTS
                        val id = call.argument<Int>("id") ?: 1001
                        val title = call.argument<String>("title") ?: "Khata"
                        val body = call.argument<String>("body") ?: ""
                        val actionUrl = call.argument<String>("actionUrl")
                        result.success(
                            KhataNotifier.showNotification(
                                context = this,
                                channelId = channelId,
                                notificationId = id,
                                title = title,
                                body = body,
                                actionUrl = actionUrl,
                            ),
                        )
                    }

                    "updateDailySnapshot" -> {
                        KhataNotifier.updateDailySnapshot(
                            context = this,
                            dayKey = call.argument<String>("dayKey") ?: "",
                            totalText = call.argument<String>("totalText") ?: "₹0",
                            count = call.argument<Int>("count") ?: 0,
                        )
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        AutoExpenseInbox.liveListener = { payload ->
                            events?.success(payload)
                        }
                    }

                    override fun onCancel(arguments: Any?) {
                        AutoExpenseInbox.liveListener = null
                    }
                },
            )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            SMS_PERMISSION_REQUEST_CODE -> {
                pendingSmsPermissionResult?.success(hasSmsPermission())
                pendingSmsPermissionResult = null
            }

            NOTIF_PERMISSION_REQUEST_CODE -> {
                pendingNotifPermissionResult?.success(KhataNotifier.hasPermission(this))
                pendingNotifPermissionResult = null
            }
        }
    }

    private fun hasSmsPermission(): Boolean {
        val receive = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECEIVE_SMS,
        ) == PackageManager.PERMISSION_GRANTED
        val read = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_SMS,
        ) == PackageManager.PERMISSION_GRANTED
        return receive && read
    }

    private fun hasNotificationAccess(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val expected = ComponentName(this, KhataNotificationListener::class.java)
            .flattenToString()
        val shortName = ComponentName(this, KhataNotificationListener::class.java)
            .flattenToShortString()
        return enabled.split(':').any { it == expected || it == shortName }
    }

    private fun readRecentSms(days: Int): List<Map<String, Any>> {
        if (!hasSmsPermission()) return emptyList()
        val cutoffMs = System.currentTimeMillis() - (days.coerceIn(1, 30) * 86_400_000L)
        val out = mutableListOf<Map<String, Any>>()
        try {
            val projection = arrayOf(
                Telephony.Sms._ID,
                Telephony.Sms.ADDRESS,
                Telephony.Sms.BODY,
                Telephony.Sms.DATE,
            )
            contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                projection,
                "${Telephony.Sms.DATE} >= ?",
                arrayOf(cutoffMs.toString()),
                "${Telephony.Sms.DATE} DESC",
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndexOrThrow(Telephony.Sms._ID)
                val addrIdx = cursor.getColumnIndexOrThrow(Telephony.Sms.ADDRESS)
                val bodyIdx = cursor.getColumnIndexOrThrow(Telephony.Sms.BODY)
                val dateIdx = cursor.getColumnIndexOrThrow(Telephony.Sms.DATE)
                while (cursor.moveToNext() && out.size < 150) {
                    val body = cursor.getString(bodyIdx)?.trim() ?: ""
                    if (body.length < 6 || !body.any { it.isDigit() }) continue
                    out.add(
                        mapOf(
                            "id" to "inbox-${cursor.getString(idIdx)}",
                            "channel" to "sms_inbox",
                            "sender" to (cursor.getString(addrIdx) ?: "SMS"),
                            "body" to body,
                            "receivedAtMs" to cursor.getLong(dateIdx),
                        ),
                    )
                }
            }
        } catch (_: Exception) {
        }
        return out
    }
}
