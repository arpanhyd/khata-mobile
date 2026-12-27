// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import 'liquid_tap.dart';
import 'trip_dialogs.dart';

/// Parses user-entered budget text (`15000`, `15,000`, `15k`, `1.5L`, `₹ 25 000`)
/// into integer paise without floating-point drift on decimal inputs.
int parseBudgetInputToPaise(String raw) {
  var cleaned = raw
      .trim()
      .toLowerCase()
      .replaceAll('₹', '')
      .replaceAll('rs.', '')
      .replaceAll('rs', '')
      .replaceAll('inr', '')
      .replaceAll(',', '')
      .replaceAll(' ', '');
  if (cleaned.isEmpty) return 0;

  var multiplier = 1;
  if (cleaned.endsWith('lac') || cleaned.endsWith('lakh')) {
    cleaned = cleaned.replaceFirst(RegExp(r'(?:lac|lakh)$'), '');
    multiplier = 100000;
  } else if (cleaned.endsWith('l')) {
    cleaned = cleaned.substring(0, cleaned.length - 1);
    multiplier = 100000;
  } else if (cleaned.endsWith('k')) {
    cleaned = cleaned.substring(0, cleaned.length - 1);
    multiplier = 1000;
  }

  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
  if (match == null) return 0;

  final intPart = int.tryParse(match.group(1) ?? '0') ?? 0;
  final fracStr = match.group(2) ?? '';
  final basePaise =
      intPart * 100 + (fracStr.isEmpty ? 0 : int.parse(fracStr.padRight(2, '0')));
  return basePaise * multiplier;
}

/// Opens the right budget editor for the currently active space on Home:
/// - Me (`SpaceType.personal`) -> Personal monthly budget dialog
/// - Family (`SpaceType.family`) -> Family total & category budgets sheet
/// - Trips (`SpaceType.trip`) -> Edit active trip (or create trip if none)
Future<void> showEditSpaceBudget(BuildContext context, KhataStore store) {
  switch (store.activeSpace) {
    case SpaceType.personal:
      return showEditPersonalBudgetDialog(context, store);
    case SpaceType.family:
      return showEditFamilyBudgetsSheet(context, store);
    case SpaceType.trip:
      final trip = store.activeTrip;
      if (trip != null) {
        return showEditTripDialog(context, store, trip);
      }
      return showCreateTripDialog(context, store);
  }
}

Future<void> showEditPersonalBudgetDialog(
  BuildContext context,
  KhataStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BudgetAmountDialog(
      title: 'Personal monthly budget',
      subtitle: 'Applies to your private "Me" space every month.',
      initialRupees: (store.personalBudgetPaise ~/ 100).toString(),
      presets: const [10000, 25000, 50000, 100000],
      onSave: store.updatePersonalBudget,
    ),
  );
}

Future<void> showEditFamilyCategoryBudgetDialog(
  BuildContext context,
  KhataStore store,
  ExpenseCategory category,
) {
  final currentPaise = store.familyBudgetsPaise[category] ?? 500000;
  return showDialog<void>(
    context: context,
    builder: (_) => _BudgetAmountDialog(
      title: '${category.label} budget',
      subtitle: 'Monthly Family budget for ${category.label.toLowerCase()}.',
      initialRupees: (currentPaise ~/ 100).toString(),
      presets: const [2000, 5000, 10000, 20000],
      onSave: (paise) => store.updateFamilyCategoryBudget(category, paise),
    ),
  );
}

Future<void> showEditFamilyTotalBudgetDialog(
  BuildContext context,
  KhataStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BudgetAmountDialog(
      title: 'Family monthly budget',
      subtitle: 'Updates the total Family budget and scales categories to match.',
      initialRupees: (store.familyTotalBudgetPaise ~/ 100).toString(),
      presets: const [30000, 50000, 75000, 100000],
      onSave: store.updateFamilyTotalBudget,
    ),
  );
}

Future<void> showEditFamilyBudgetsSheet(
  BuildContext context,
  KhataStore store,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.khata.scrim,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 220),
      reverseDuration: Duration(milliseconds: 160),
    ),
    builder: (_) => _FamilyBudgetsSheet(store: store),
  );
}

class _BudgetAmountDialog extends StatefulWidget {
  const _BudgetAmountDialog({
    required this.title,
    required this.subtitle,
    required this.initialRupees,
    required this.presets,
    required this.onSave,
  });

  final String title;
  final String subtitle;
  final String initialRupees;
  final List<int> presets;
  final ValueChanged<int> onSave;

  @override
  State<_BudgetAmountDialog> createState() => _BudgetAmountDialogState();
}

class _BudgetAmountDialogState extends State<_BudgetAmountDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialRupees);
    _ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _ctrl.text.length,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final paise = parseBudgetInputToPaise(_ctrl.text);
    if (paise <= 0) {
      setState(() => _error = 'Enter a valid amount (e.g. 25000 or 25k)');
      return;
    }
    widget.onSave(paise);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return AlertDialog(
      backgroundColor: kc.surface,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.subtitle,
            style: TextStyle(fontSize: 12.5, color: kc.inkMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            autofocus: true,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              prefixText: '₹ ',
              hintText: 'e.g. 25000 or 25k',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.presets.map((rupees) {
              return ActionChip(
                label: Text(formatINR(rupees * 100)),
                onPressed: () {
                  setState(() {
                    _error = null;
                    _ctrl.text = rupees.toString();
                    _ctrl.selection = TextSelection.collapsed(
                      offset: _ctrl.text.length,
                    );
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kc.primary,
            foregroundColor: kc.primaryFg,
          ),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _FamilyBudgetsSheet extends StatelessWidget {
  const _FamilyBudgetsSheet({required this.store});

  final KhataStore store;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final totalPaise = store.familyTotalBudgetPaise;
        return Container(
          decoration: BoxDecoration(
            color: kc.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: kc.surfaceBorder),
          ),
          padding: EdgeInsets.fromLTRB(18, 12, 18, 20 + bottomInset),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: kc.surfaceBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Family Budgets',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: kc.ink,
                              ),
                            ),
                            Text(
                              'Edit total budget or individual categories',
                              style: TextStyle(fontSize: 12.5, color: kc.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      LiquidTap(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => showEditFamilyTotalBudgetDialog(context, store),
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
                              Icon(Icons.edit_rounded, size: 15, color: kc.primary),
                              const SizedBox(width: 5),
                              Text(
                                'Total: ${formatINR(totalPaise)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: kc.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...ExpenseCategory.values.map((cat) {
                    final limit = store.familyBudgetsPaise[cat] ?? 500000;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: LiquidTap(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => showEditFamilyCategoryBudgetDialog(
                          context,
                          store,
                          cat,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: kc.surfaceTonal,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: cat.softBg,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(cat.icon, color: cat.color, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  cat.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: kc.ink,
                                  ),
                                ),
                              ),
                              Text(
                                formatINR(limit),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: kc.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.edit_rounded,
                                size: 15,
                                color: kc.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
