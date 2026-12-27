// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/services.dart';
import 'app_updater.dart';

typedef NotificationDispatchFn =
    Future<bool> Function({
      required String channelId,
      required int id,
      required String title,
      required String body,
      String? actionUrl,
    });

class NotificationStatus {
  const NotificationStatus({
    required this.hasPermission,
    required this.updatesEnabled,
    required this.budgetsEnabled,
    required this.autoLogNotifEnabled,
    required this.dailyRecapEnabled,
  });

  final bool hasPermission;
  final bool updatesEnabled;
  final bool budgetsEnabled;
  final bool autoLogNotifEnabled;
  final bool dailyRecapEnabled;

  static const defaults = NotificationStatus(
    hasPermission: false,
    updatesEnabled: true,
    budgetsEnabled: true,
    autoLogNotifEnabled: true,
    dailyRecapEnabled: true,
  );
}

class NotificationService {
  static const _channel = MethodChannel('app.khata.khata_mobile/notifications');

  static const String channelUpdates = 'khata_updates';
  static const String channelAutoExpenses = 'khata_auto_expenses';
  static const String channelAlerts = 'khata_alerts';

  static Future<NotificationStatus> getStatus() async {
    try {
      final map = await _channel.invokeMapMethod<dynamic, dynamic>('getStatus');
      if (map == null) return NotificationStatus.defaults;
      return NotificationStatus(
        hasPermission: (map['hasPermission'] as bool?) ?? false,
        updatesEnabled: (map['updatesEnabled'] as bool?) ?? true,
        budgetsEnabled: (map['budgetsEnabled'] as bool?) ?? true,
        autoLogNotifEnabled: (map['autoLogNotifEnabled'] as bool?) ?? true,
        dailyRecapEnabled: (map['dailyRecapEnabled'] as bool?) ?? true,
      );
    } catch (_) {
      return NotificationStatus.defaults;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setConfig({
    required bool updatesEnabled,
    required bool budgetsEnabled,
    required bool autoLogNotifEnabled,
    required bool dailyRecapEnabled,
  }) async {
    try {
      await _channel.invokeMethod<bool>('setConfig', {
        'updatesEnabled': updatesEnabled,
        'budgetsEnabled': budgetsEnabled,
        'autoLogNotifEnabled': autoLogNotifEnabled,
        'dailyRecapEnabled': dailyRecapEnabled,
        'installedVersion': kKhataAppVersion,
      });
    } catch (_) {}
  }

  static Future<bool> showLocalNotification({
    required String channelId,
    required int id,
    required String title,
    required String body,
    String? actionUrl,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('showLocalNotification', {
        'channelId': channelId,
        'id': id,
        'title': title,
        'body': body,
        if (actionUrl != null) 'actionUrl': actionUrl,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> showUpdateNotification(AppUpdateInfo info) {
    final sizePart = info.apkSizeBytes != null
        ? ' · ${formatApkSize(info.apkSizeBytes!)}'
        : '';
    return showLocalNotification(
      channelId: channelUpdates,
      id: 9001,
      title: 'Khata ${info.tagName} is ready$sizePart',
      body: 'Tap to download and install the latest signed APK.',
      actionUrl: info.apkDownloadUrl ?? info.releaseUrl,
    );
  }

  static Future<bool> showTestNotification() {
    return showLocalNotification(
      channelId: channelAlerts,
      id: 9099,
      title: 'Khata notifications are active',
      body:
          'You will be notified for app updates, 80%/100% budget limits, and daily recaps.',
    );
  }

  static Future<void> updateDailySnapshot({
    required String dayKey,
    required String totalText,
    required int count,
  }) async {
    try {
      await _channel.invokeMethod<bool>('updateDailySnapshot', {
        'dayKey': dayKey,
        'totalText': totalText,
        'count': count,
      });
    } catch (_) {}
  }
}
