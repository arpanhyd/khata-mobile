import 'package:flutter/material.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../widgets/budget_ring.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/odometer_text.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key, required this.store});

  final KhataStore store;

  void _editCategoryBudget(BuildContext context, ExpenseCategory cat) {
    final current = store.familyBudgetsPaise[cat] ?? 500000;
    showDialog<void>(
      context: context,
      builder: (_) => _EditCategoryBudgetDialog(
        category: cat,
        initialRupees: (current ~/ 100).toString(),
        onSave: (paise) => store.updateFamilyCategoryBudget(cat, paise),
      ),
    );
  }

  void _addMemberDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddMemberDialog(
        onAdd: store.addFamilyMember,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final familyTotal = store.monthTotalPaise(SpaceType.family);
    final familyBudget = store.familyTotalBudgetPaise;
    final pct = familyBudget > 0 ? (familyTotal * 100) ~/ familyBudget : 0;

    final familyExpenses = store.expensesForSpace(SpaceType.family);
    final byMember = <String, int>{
      for (final m in store.familyMembers) m: 0,
    };
    for (final e in familyExpenses) {
      byMember[e.payerName] = (byMember[e.payerName] ?? 0) + e.amountPaise;
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 130),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Family Space',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: kc.ink,
                      ),
                    ),
                    Text(
                      'Shared budgets for you & your parents',
                      style: TextStyle(fontSize: 13, color: kc.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              LiquidTap(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _addMemberDialog(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: kc.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kc.surfaceBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_add_alt_1_rounded,
                          size: 17, color: kc.ink),
                      const SizedBox(width: 5),
                      Text(
                        'Add',
                        style: TextStyle(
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
          const SizedBox(height: 14),

          // Hero Summary Card (lightweight translucent frosted decoration inside ListView)
          GlassSurface(
            useBlur: false,
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${formatIstMonthYear(DateTime.now())} total',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: kc.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: OdometerText(
                          text: formatINR(familyTotal),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: kc.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'of ${formatINR(familyBudget)} monthly budget',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: kc.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                BudgetRing(percent: pct, size: 80),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Text(
            'PAID BY MEMBERS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: kc.inkSubtle,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 82,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: byMember.entries.map((entry) {
                return Container(
                  width: 126,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: kc.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: kc.surfaceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        entry.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: kc.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatINR(entry.value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: kc.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'CATEGORY BUDGETS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: kc.inkSubtle,
                  ),
                ),
              ),
              Text(
                'Tap to edit',
                style: TextStyle(fontSize: 11.5, color: kc.inkSubtle),
              ),
            ],
          ),
          const SizedBox(height: 10),

          ...ExpenseCategory.values.map((cat) {
            final spent = store.categoryMonthTotalPaise(
              cat,
              space: SpaceType.family,
            );
            final limit = store.familyBudgetsPaise[cat] ?? 500000;
            final ratio = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
            final catPct = limit > 0 ? (spent * 100) ~/ limit : 0;
            final barColor = catPct >= 100
                ? kc.danger
                : catPct >= 80
                    ? kc.warm
                    : cat.color;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LiquidTap(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _editCategoryBudget(context, cat),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: kc.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: kc.surfaceBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: cat.softBg,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(cat.icon, color: cat.color, size: 19),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              cat.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: kc.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${formatINR(spent)} / ${formatINR(limit)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: kc.inkMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: kc.surfaceTonal,
                          valueColor: AlwaysStoppedAnimation(barColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _EditCategoryBudgetDialog extends StatefulWidget {
  const _EditCategoryBudgetDialog({
    required this.category,
    required this.initialRupees,
    required this.onSave,
  });

  final ExpenseCategory category;
  final String initialRupees;
  final ValueChanged<int> onSave;

  @override
  State<_EditCategoryBudgetDialog> createState() =>
      _EditCategoryBudgetDialogState();
}

class _EditCategoryBudgetDialogState extends State<_EditCategoryBudgetDialog> {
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
      title: Text('${widget.category.label} budget'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: const InputDecoration(
          prefixText: '₹ ',
          labelText: 'Monthly limit',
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

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog({required this.onAdd});

  final ValueChanged<String> onAdd;

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _ctrl = TextEditingController();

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
      title: const Text('Add family member'),
      content: TextField(
        controller: _ctrl,
        textCapitalization: TextCapitalization.words,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'e.g. Didi, Grandpa',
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
            widget.onAdd(_ctrl.text);
            Navigator.pop(context);
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
