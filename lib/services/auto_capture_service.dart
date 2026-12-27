// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'dart:async';
import 'package:flutter/services.dart';
import 'sms_tx_parser.dart';

class AutoCaptureStatus {
  const AutoCaptureStatus({
    required this.hasSmsPermission,
    required this.hasNotificationAccess,
    required this.smsEnabled,
    required this.notifEnabled,
    required this.pendingCount,
  });

  final bool hasSmsPermission;
  final bool hasNotificationAccess;
  final bool smsEnabled;
  final bool notifEnabled;
  final int pendingCount;

  static const empty = AutoCaptureStatus(
    hasSmsPermission: false,
    hasNotificationAccess: false,
    smsEnabled: false,
    notifEnabled: false,
    pendingCount: 0,
  );
}

class AutoCaptureService {
  static const _method = MethodChannel('app.khata.khata_mobile/auto_capture');
  static const _events =
      EventChannel('app.khata.khata_mobile/auto_capture_stream');

  static Future<AutoCaptureStatus> getStatus() async {
    try {
      final map = await _method.invokeMapMethod<dynamic, dynamic>('getStatus');
      if (map == null) return AutoCaptureStatus.empty;
      return AutoCaptureStatus(
        hasSmsPermission: (map['hasSmsPermission'] as bool?) ?? false,
        hasNotificationAccess: (map['hasNotificationAccess'] as bool?) ?? false,
        smsEnabled: (map['smsEnabled'] as bool?) ?? false,
        notifEnabled: (map['notifEnabled'] as bool?) ?? false,
        pendingCount: (map['pendingCount'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return AutoCaptureStatus.empty;
    }
  }

  static Future<void> setConfig({
    required bool smsEnabled,
    required bool notifEnabled,
  }) async {
    try {
      await _method.invokeMethod<bool>('setConfig', {
        'smsEnabled': smsEnabled,
        'notifEnabled': notifEnabled,
      });
    } catch (_) {}
  }

  static Future<bool> requestSmsPermission() async {
    try {
      final ok = await _method.invokeMethod<bool>('requestSmsPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openNotificationAccessSettings() async {
    try {
      final ok =
          await _method.invokeMethod<bool>('openNotificationAccessSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAppInfoSettings() async {
    try {
      final ok = await _method.invokeMethod<bool>('openAppInfoSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<AutoCaptureRawEvent>> drainPendingEvents() async {
    try {
      final raw =
          await _method.invokeListMethod<dynamic>('drainPendingEvents');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(AutoCaptureRawEvent.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<AutoCaptureRawEvent>> scanRecentSms({int days = 7}) async {
    try {
      final raw = await _method.invokeListMethod<dynamic>('scanRecentSms', {
        'days': days,
      });
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(AutoCaptureRawEvent.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Stream<AutoCaptureRawEvent> liveEvents() {
    return _events.receiveBroadcastStream().where((e) => e is Map).map(
          (e) => AutoCaptureRawEvent.fromMap(e as Map<dynamic, dynamic>),
        );
  }
}
