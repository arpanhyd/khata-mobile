// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../services/auto_capture_service.dart';
import '../services/notification_service.dart';
import 'liquid_tap.dart';

class NotificationsCard extends StatefulWidget {
  const NotificationsCard({super.key, required this.store});

  final KhataStore store;

  @override
  State<NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends State<NotificationsCard>
    with WidgetsBindingObserver {
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final s = await NotificationService.getStatus();
    if (!mounted) return;
    setState(() => _hasPermission = s.hasPermission);
  }

  Future<void> _askPermission() async {
    final granted = await NotificationService.requestPermission();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (!granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Notification permission disabled. Enable it in App Info → Notifications.',
          ),
          action: SnackBarAction(
            label: 'App Info',
            onPressed: AutoCaptureService.openAppInfoSettings,
          ),
        ),
      );
    }
  }

  Future<void> _toggle({
    bool? updates,
    bool? budgets,
    bool? autoLog,
    bool? dailyRecap,
  }) async {
    final turningOn =
        (updates ?? false) ||
        (budgets ?? false) ||
        (autoLog ?? false) ||
        (dailyRecap ?? false);
    if (turningOn && !_hasPermission) {
      await _askPermission();
    }
    await widget.store.setNotificationConfig(
      updatesEnabled: updates,
      budgetsEnabled: budgets,
      autoLogEnabled: autoLog,
      dailyRecapEnabled: dailyRecap,
    );
  }

  Future<void> _sendTest() async {
    if (!_hasPermission) {
      await _askPermission();
      if (!_hasPermission || !mounted) return;
    }
    final sent = await NotificationService.showTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Test notification sent — check your notification shade!'
              : 'Could not send notification. Check Android notification settings.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final store = widget.store;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kc.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kc.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: kc.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  color: kc.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          'Important Notifications',
                          style: KhataType.ui(
                            fontSize: 15,
                            weight: FontWeight.w800,
                            color: kc.ink,
                          ),
                        ),
                        GestureDetector(
                          onTap: _hasPermission ? null : _askPermission,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  _hasPermission ? kc.waSoft : kc.surfaceTonal,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _hasPermission ? 'Allowed' : 'Tap to allow',
                              style: KhataType.mono(
                                fontSize: 9.5,
                                weight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: _hasPermission ? kc.wa : kc.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'App updates, budget warnings & calm daily recaps',
                      style: TextStyle(fontSize: 12, color: kc.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _switchRow(
            kc: kc,
            title: 'App Update Alerts',
            subtitle: 'Checks GitHub Releases daily & notifies when a new APK lands',
            value: store.notifUpdatesEnabled,
            onChanged: (v) => _toggle(updates: v),
          ),
          Divider(height: 16, color: kc.surfaceBorder),

          _switchRow(
            kc: kc,
            title: 'Budget Alerts (80% & 100%)',
            subtitle: 'Warns once when Me, Family, or Trip budgets near limit',
            value: store.notifBudgetsEnabled,
            onChanged: (v) => _toggle(budgets: v),
          ),
          Divider(height: 16, color: kc.surfaceBorder),

          _switchRow(
            kc: kc,
            title: 'Background Spend Alerts',
            subtitle: 'Confirms captured bank SMS / UPI spends in your shade',
            value: store.notifAutoLogEnabled,
            onChanged: (v) => _toggle(autoLog: v),
          ),
          Divider(height: 16, color: kc.surfaceBorder),

          _switchRow(
            kc: kc,
            title: 'Daily 9 PM IST Recap',
            subtitle: 'One calm evening summary when you logged expenses today',
            value: store.notifDailyRecapEnabled,
            onChanged: (v) => _toggle(dailyRecap: v),
          ),

          const SizedBox(height: 10),
          LiquidTap(
            borderRadius: BorderRadius.circular(999),
            onTap: _sendTest,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: kc.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 16,
                    color: kc.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Send test notification',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KhataType.ui(
                        fontSize: 12.5,
                        weight: FontWeight.w700,
                        color: kc.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchRow({
    required KhataColors kc,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: kc.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: kc.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: value,
          activeTrackColor: kc.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
