import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  final KhataStore store;

  void _editPersonalBudget(BuildContext context) {
    final ctrl = TextEditingController(
      text: (store.personalBudgetPaise ~/ 100).toString(),
    );
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final kc = ctx.khata;
        return AlertDialog(
          backgroundColor: kc.surface,
          title: const Text('Personal monthly budget'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(
              prefixText: '₹ ',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kc.primary,
                foregroundColor: kc.primaryFg,
              ),
              onPressed: () {
                final paise = parseRupeesToPaise(ctrl.text);
                if (paise > 0) store.updatePersonalBudget(paise);
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset sample data?'),
        content: const Text(
          'This restores the default Personal, Family, and Goa Trip sample entries.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              store.resetSampleData();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sample data restored')),
              );
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 130),
        children: [
          Text(
            'Settings',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: kc.ink,
            ),
          ),
          Text(
            'Stored privately on this device · Asia/Kolkata (IST)',
            style: TextStyle(fontSize: 13, color: kc.inkMuted),
          ),
          const SizedBox(height: 18),

          _card(
            kc: kc,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appearance',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: kc.ink,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_rounded, size: 17),
                    ),
                  ],
                  selected: {store.themeMode},
                  onSelectionChanged: (s) {
                    HapticFeedback.selectionClick();
                    store.setThemeMode(s.first);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _tile(
            kc: kc,
            icon: Icons.savings_rounded,
            title: 'Personal monthly budget',
            subtitle: formatINR(store.personalBudgetPaise),
            onTap: () => _editPersonalBudget(context),
          ),
          const SizedBox(height: 10),

          _tile(
            kc: kc,
            icon: Icons.download_rounded,
            title: 'Export expenses as CSV',
            subtitle: '${store.allExpenses.length} entries copied to clipboard',
            onTap: () async {
              final csv = store.exportCsv();
              await Clipboard.setData(ClipboardData(text: csv));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('CSV exported to clipboard! Paste into Sheets.'),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          _tile(
            kc: kc,
            icon: Icons.restore_rounded,
            title: 'Restore sample data',
            subtitle: 'Reload Me, Family, and Goa Trip demo entries',
            onTap: () => _confirmReset(context),
          ),
          const SizedBox(height: 10),

          _tile(
            kc: kc,
            icon: Icons.delete_sweep_rounded,
            iconColor: kc.danger,
            title: 'Clear all expenses',
            subtitle: 'Start with a clean empty ledger',
            onTap: () {
              store.clearAllExpenses();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All expenses cleared')),
              );
            },
          ),
          const SizedBox(height: 18),

          _card(
            kc: kc,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Khata Mobile v1.0',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: kc.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '• Money stored as exact integer paise\n'
                  '• Timezone: Asia/Kolkata (IST)\n'
                  '• Offline-first local storage (no API server required)\n'
                  '• Respects Android reduced-motion settings',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: kc.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required KhataColors kc, required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kc.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: kc.surfaceBorder),
        ),
        child: child,
      );

  Widget _tile({
    required KhataColors kc,
    required IconData icon,
    Color? iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: kc.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: kc.surfaceBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (iconColor ?? kc.primary).withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor ?? kc.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: kc.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: kc.inkMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: kc.inkSubtle),
            ],
          ),
        ),
      ),
    );
  }
}
