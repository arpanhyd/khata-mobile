// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../services/auto_capture_service.dart';
import 'liquid_tap.dart';

class AutoCaptureCard extends StatefulWidget {
  const AutoCaptureCard({super.key, required this.store});

  final KhataStore store;

  @override
  State<AutoCaptureCard> createState() => _AutoCaptureCardState();
}

class _AutoCaptureCardState extends State<AutoCaptureCard>
    with WidgetsBindingObserver {
  AutoCaptureStatus _status = AutoCaptureStatus.empty;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    final s = await AutoCaptureService.getStatus();
    if (!mounted) return;
    setState(() => _status = s);
  }

  Future<void> _toggleNotifications(bool value) async {
    await widget.store.setAutoCaptureConfig(notifEnabled: value);
    if (value && !_status.hasNotificationAccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Enable "Khata Auto-Track" in Notification Access. On Android 13+, tap App Info → ⋮ → Allow restricted settings first if greyed out.',
          ),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'App Info',
            onPressed: AutoCaptureService.openAppInfoSettings,
          ),
        ),
      );
      await AutoCaptureService.openNotificationAccessSettings();
    }
    await _refreshStatus();
  }

  Future<void> _toggleSms(bool value) async {
    if (!value) {
      await widget.store.setAutoCaptureConfig(smsEnabled: false);
      await _refreshStatus();
      return;
    }

    var granted = _status.hasSmsPermission;
    if (!granted) {
      granted = await AutoCaptureService.requestSmsPermission();
    }

    if (!mounted) return;
    if (granted) {
      await widget.store.setAutoCaptureConfig(smsEnabled: true);
    } else {
      await widget.store.setAutoCaptureConfig(smsEnabled: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'SMS permission not granted. If greyed out on Android 13+, open App Info → ⋮ → Allow restricted settings.',
          ),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'App Info',
            onPressed: AutoCaptureService.openAppInfoSettings,
          ),
        ),
      );
    }
    await _refreshStatus();
  }

  Future<void> _importRecentSms() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    final events = await AutoCaptureService.scanRecentSms(days: 7);
    final added = await widget.store.ingestAutoCaptureBatch(events);
    if (!mounted) return;
    setState(() => _scanning = false);

    final total = added.fold<int>(0, (s, e) => s + e.amountPaise);
    final msg = added.isEmpty
        ? 'No new debit SMS found in the last 7 days.'
        : 'Imported ${added.length} expense${added.length == 1 ? '' : 's'} (${formatINR(total)}).';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final store = widget.store;
    final notifReady = _status.hasNotificationAccess;
    final smsReady = _status.hasSmsPermission;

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
                  Icons.bolt_rounded,
                  color: kc.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Auto-Track Expenses',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: kc.ink,
                      ),
                    ),
                    Text(
                      '100% on-device offline parsing · UTR deduplicated',
                      style: TextStyle(fontSize: 12, color: kc.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 1. Notification Listener Toggle (Recommended)
          _switchRow(
            kc: kc,
            title: 'UPI & App Notifications',
            badge: notifReady ? 'Active' : 'Needs access',
            badgeOk: notifReady,
            subtitle: 'Reads GPay, PhonePe, Paytm & Messages alerts',
            value: store.autoNotifEnabled,
            onChanged: _toggleNotifications,
          ),
          Divider(height: 18, color: kc.surfaceBorder),

          // 2. Direct SMS Listener Toggle
          _switchRow(
            kc: kc,
            title: 'Bank & UPI SMS Alerts',
            badge: smsReady ? 'Allowed' : 'Needs SMS',
            badgeOk: smsReady,
            subtitle: 'Catches bank/card debits even if notifications are muted',
            value: store.autoSmsEnabled,
            onChanged: _toggleSms,
          ),

          // 3. Optional 7-day import + Android Restricted Settings shortcut
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (smsReady)
                LiquidTap(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _importRecentSms,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: kc.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_scanning)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kc.primary,
                            ),
                          )
                        else
                          Icon(
                            Icons.history_rounded,
                            size: 16,
                            color: kc.primary,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          _scanning ? 'Scanning…' : 'Import last 7 days SMS',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: kc.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if ((store.autoNotifEnabled && !notifReady) ||
                  (!smsReady && store.autoSmsEnabled))
                LiquidTap(
                  borderRadius: BorderRadius.circular(999),
                  onTap: AutoCaptureService.openAppInfoSettings,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: kc.surfaceTonal,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.admin_panel_settings_rounded,
                          size: 15,
                          color: kc.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Allow restricted settings',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: kc.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // 4. Optional Gemini Unknown Merchant Categorizer (only when key is saved)
          if (store.hasGeminiKey) ...[
            Divider(height: 20, color: kc.surfaceBorder),
            _switchRow(
              kc: kc,
              title: 'Gemini unknown merchants',
              badge: store.autoGeminiUnknownEnabled ? 'Opted in' : 'Offline only',
              badgeOk: store.autoGeminiUnknownEnabled,
              subtitle:
                  'Sends only unfamiliar merchant names—never raw SMS, OTPs, or balances',
              value: store.autoGeminiUnknownEnabled,
              onChanged: (v) =>
                  store.setAutoCaptureConfig(geminiUnknownEnabled: v),
            ),
          ],
        ],
      ),
    );
  }

  Widget _switchRow({
    required KhataColors kc,
    required String title,
    required String badge,
    required bool badgeOk,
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
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: kc.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeOk ? kc.waSoft : kc.surfaceTonal,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeOk ? kc.wa : kc.inkMuted,
                      ),
                    ),
                  ),
                ],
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
