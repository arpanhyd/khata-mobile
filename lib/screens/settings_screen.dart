import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../services/app_updater.dart';
import '../services/gemini_brain.dart';
import '../widgets/auto_capture_card.dart';
import '../widgets/gemini_key_dialog.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/notifications_card.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  final KhataStore store;

  void _editPersonalBudget(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _EditPersonalBudgetDialog(
        initialRupees: (store.personalBudgetPaise ~/ 100).toString(),
        onSave: store.updatePersonalBudget,
      ),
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

  void _confirmClearAll(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all expenses?'),
        content: const Text(
          'This permanently removes every expense across Personal, Family, and Trips.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.khata.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              store.clearAllExpenses();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All expenses cleared')),
              );
            },
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text(
                          'System',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: Icon(Icons.brightness_auto_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text(
                          'Light',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: Icon(Icons.light_mode_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text(
                          'Dark',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: Icon(Icons.dark_mode_rounded, size: 17),
                      ),
                    ],
                    selected: {store.themeMode},
                    onSelectionChanged: (s) {
                      HapticFeedback.selectionClick();
                      store.setThemeMode(s.first);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Color Theme',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: kc.inkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: KhataThemePalette.values.map((palette) {
                    final selected = store.themePalette == palette;
                    final swatch =
                        isDark ? palette.darkSwatch : palette.lightSwatch;

                    return LiquidTap(
                      borderRadius: BorderRadius.circular(16),
                      pressScale: 0.94,
                      onTap: () => store.setThemePalette(palette),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? kc.primarySoft : kc.surfaceTonal,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? swatch : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 11,
                                      color: isDark ? Colors.black : Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              palette.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: kc.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _tile(
            kc: kc,
            icon: Icons.auto_awesome_rounded,
            title: 'Gemini AI Brain',
            subtitle: store.hasGeminiKey
                ? 'Connected (${GeminiBrain.defaultModel})'
                : 'Off — using offline parser (tap to add key)',
            onTap: () => showGeminiKeyDialog(context, store),
          ),
          const SizedBox(height: 12),

          AutoCaptureCard(store: store),
          const SizedBox(height: 12),

          NotificationsCard(store: store),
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

          _UpdateCheckTile(kc: kc),
          const SizedBox(height: 10),

          _tile(
            kc: kc,
            icon: Icons.autorenew_rounded,
            title: 'Auto-update via Obtainium',
            subtitle: 'Copy https://github.com/$kKhataGitHubRepo',
            onTap: () async {
              await Clipboard.setData(
                const ClipboardData(
                  text: 'https://github.com/$kKhataGitHubRepo',
                ),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'GitHub repo URL copied! Paste into Obtainium for automatic APK updates.',
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          _tile(
            kc: kc,
            icon: Icons.delete_sweep_rounded,
            iconColor: kc.danger,
            title: 'Clear all expenses',
            subtitle: 'Start with a clean empty ledger',
            onTap: () => _confirmClearAll(context),
          ),
          const SizedBox(height: 18),

          _card(
            kc: kc,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Khata Mobile v$kKhataAppVersion',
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
                  '• Gemini AI + offline parser fallback\n'
                  '• 5 expressive themes · 120Hz liquid glass',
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
    return LiquidTap(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: kc.surface,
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
    );
  }
}

class _EditPersonalBudgetDialog extends StatefulWidget {
  const _EditPersonalBudgetDialog({
    required this.initialRupees,
    required this.onSave,
  });

  final String initialRupees;
  final ValueChanged<int> onSave;

  @override
  State<_EditPersonalBudgetDialog> createState() =>
      _EditPersonalBudgetDialogState();
}

class _EditPersonalBudgetDialogState extends State<_EditPersonalBudgetDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialRupees);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return AlertDialog(
      backgroundColor: kc.surface,
      title: const Text('Personal monthly budget'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: const InputDecoration(
          prefixText: '₹ ',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kc.primary,
            foregroundColor: kc.primaryFg,
          ),
          onPressed: () {
            final paise = parseRupeesToPaise(_ctrl.text);
            if (paise > 0) widget.onSave(paise);
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _UpdateCheckTile extends StatefulWidget {
  const _UpdateCheckTile({required this.kc});

  final KhataColors kc;

  @override
  State<_UpdateCheckTile> createState() => _UpdateCheckTileState();
}

class _UpdateCheckTileState extends State<_UpdateCheckTile> {
  bool _checking = false;

  Future<void> _runCheck() async {
    if (_checking) return;
    setState(() => _checking = true);
    final info = await AppUpdater().checkForUpdate();
    if (!mounted) return;
    setState(() => _checking = false);

    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't reach GitHub — check your internet connection."),
        ),
      );
      return;
    }

    if (info.hasUpdate) {
      await showAppUpdateDialog(context, info);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("You're on the latest version (v$kKhataAppVersion)."),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = widget.kc;
    return LiquidTap(
      borderRadius: BorderRadius.circular(20),
      pressScale: 0.98,
      onTap: _runCheck,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: kc.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kc.surfaceBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: kc.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: kc.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Check for updates',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: kc.ink,
                    ),
                  ),
                  Text(
                    _checking
                        ? 'Checking GitHub Releases…'
                        : 'Installed v$kKhataAppVersion · Tap to check',
                    style: TextStyle(fontSize: 12.5, color: kc.inkMuted),
                  ),
                ],
              ),
            ),
            if (_checking)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: kc.primary,
                ),
              )
            else
              Icon(Icons.chevron_right_rounded, color: kc.inkMuted),
          ],
        ),
      ),
    );
  }
}
