// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import 'glass_surface.dart';
import 'liquid_tap.dart';
import 'odometer_text.dart';

class AddExpenseResult {
  const AddExpenseResult({
    required this.expense,
    required this.originRect,
    required this.isEdit,
  });

  final Expense expense;
  final Rect? originRect;
  final bool isEdit;
}

/// Frosted glass Add / Edit Expense bottom sheet with isolated ValueNotifier
/// keypad updates, rolling digit display, category icon chips, payer selector,
/// inline-validated trip split editor (equal/exact/percent), and 120Hz keypad.
class AddExpenseSheet extends StatefulWidget {
  const AddExpenseSheet({
    super.key,
    required this.store,
    this.editingExpense,
    this.initialCategory,
    required this.onSubmitted,
  });

  final KhataStore store;
  final Expense? editingExpense;
  final ExpenseCategory? initialCategory;
  final void Function(AddExpenseResult result) onSubmitted;

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final _amountKey = GlobalKey();
  late final TextEditingController _noteController;
  late final ValueNotifier<String> _rawInputNotifier;

  late ExpenseCategory _category;
  late SpaceType _space;
  String? _tripId;
  late String _payerName;
  SplitMode _splitMode = SplitMode.equal;
  late Set<String> _selectedMemberIds;
  final Map<String, int> _exactPaise = {};
  final Map<String, int> _percents = {};
  final Map<String, TextEditingController> _percentControllers = {};
  final Map<String, TextEditingController> _exactControllers = {};
  bool _showSplitEditor = false;
  String? _splitError;
  Animation<double>? _routeAnimation;
  bool _sheetSettled = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingExpense;
    if (edit != null) {
      _rawInputNotifier = ValueNotifier(_formatPaiseForInput(edit.amountPaise));
      _category = edit.category;
      _space = edit.space;
      _tripId = edit.tripId ?? widget.store.activeTripId;
      _payerName = edit.payerName;
      _splitMode = edit.splitMode;
      _noteController = TextEditingController(text: edit.title);
      _selectedMemberIds = edit.splits.keys.toSet();
      _exactPaise.addAll(edit.splits);
      if (edit.amountPaise > 0 && edit.splits.isNotEmpty) {
        for (final entry in edit.splits.entries) {
          _percents[entry.key] =
              ((entry.value * 100) / edit.amountPaise).round();
        }
      }
    } else {
      _rawInputNotifier = ValueNotifier('0');
      _category = widget.initialCategory ??
          widget.store.activeCategoryFilter ??
          ExpenseCategory.food;
      _space = widget.store.activeSpace;
      _tripId = widget.store.activeTripId;
      _payerName = 'You';
      _noteController = TextEditingController();
      final trip = widget.store.tripById(_tripId);
      _selectedMemberIds = trip?.members.map((m) => m.id).toSet() ?? {};
      _syncDefaultPercents();
    }
    _syncSplitControllers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnimation) {
      _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
      _routeAnimation = anim;
      if (anim == null || anim.status == AnimationStatus.completed) {
        _sheetSettled = true;
      } else {
        _sheetSettled = false;
        anim.addStatusListener(_onRouteAnimationStatus);
      }
    }
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    final settled = status == AnimationStatus.completed;
    if (settled != _sheetSettled && mounted) {
      setState(() => _sheetSettled = settled);
    }
  }

  String _formatPaiseForInput(int paise) {
    if (paise <= 0) return '0';
    final rupees = paise ~/ 100;
    final rem = paise % 100;
    return rem == 0 ? '$rupees' : '$rupees.${rem.toString().padLeft(2, '0')}';
  }

  void _syncDefaultPercents() {
    final ids = _selectedMemberIds.toList();
    _percents.clear();
    if (ids.isEmpty) {
      _syncPercentControllers();
      return;
    }
    final base = 100 ~/ ids.length;
    final rem = 100 % ids.length;
    for (var i = 0; i < ids.length; i++) {
      _percents[ids[i]] = base + (i < rem ? 1 : 0);
    }
    _syncPercentControllers();
  }

  void _syncSplitControllers() {
    _syncPercentControllers();
    _syncExactControllers();
  }

  void _syncPercentControllers() {
    final trip = widget.store.tripById(_tripId);
    final members = trip?.members ?? const <TripMember>[];
    for (final m in members) {
      final text = '${_percents[m.id] ?? 0}';
      final existing = _percentControllers[m.id];
      if (existing == null) {
        _percentControllers[m.id] = TextEditingController(text: text);
      } else if (existing.text != text) {
        existing.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  void _syncExactControllers() {
    final trip = widget.store.tripById(_tripId);
    final members = trip?.members ?? const <TripMember>[];
    for (final m in members) {
      final text = _formatPaiseForInput(_exactPaise[m.id] ?? 0);
      final existing = _exactControllers[m.id];
      if (existing == null) {
        _exactControllers[m.id] = TextEditingController(text: text);
      } else if (existing.text != text) {
        existing.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _noteController.dispose();
    _rawInputNotifier.dispose();
    for (final c in _percentControllers.values) {
      c.dispose();
    }
    for (final c in _exactControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onKeyTap(String key) {
    final current = _rawInputNotifier.value;
    String next = current;
    if (key == 'back') {
      next = current.length <= 1
          ? '0'
          : current.substring(0, current.length - 1);
    } else if (key == '.') {
      if (!current.contains('.')) next = '$current.';
    } else {
      if (current == '0') {
        next = key;
      } else {
        final parts = current.split('.');
        if (parts.length > 1 && parts[1].length >= 2) return;
        if (parts.length == 1 && parts[0].length >= 7) return;
        next = '$current$key';
      }
    }
    if (next != current) {
      _rawInputNotifier.value = next;
      if (_splitError != null) {
        setState(() => _splitError = null);
      }
    }
  }

  List<String> _payerChoices() {
    if (_space == SpaceType.family) return widget.store.familyMembers;
    if (_space == SpaceType.trip) {
      final trip = widget.store.tripById(_tripId);
      if (trip != null) return trip.members.map((m) => m.name).toList();
    }
    return const ['You'];
  }

  void _save() {
    final amountPaise = parseRupeesToPaise(_rawInputNotifier.value);
    if (amountPaise <= 0) return;

    Map<String, int> splits = const {};
    String? payerMemberId;
    final trip = _space == SpaceType.trip ? widget.store.tripById(_tripId) : null;

    if (trip != null) {
      final memberIds = _selectedMemberIds.isEmpty
          ? trip.members.map((m) => m.id).toList()
          : _selectedMemberIds.toList();

      final payerMember = trip.members
              .where((m) => m.name.toLowerCase() == _payerName.toLowerCase())
              .firstOrNull ??
          trip.members.first;
      payerMemberId = payerMember.id;

      if (_splitMode == SplitMode.equal) {
        splits = splitEqualPaise(amountPaise, memberIds);
      } else if (_splitMode == SplitMode.percent) {
        final pctMap = {
          for (final id in memberIds) id: _percents[id] ?? 0,
        };
        final pctSum = pctMap.values.fold(0, (a, b) => a + b);
        if (pctSum != 100) {
          HapticFeedback.heavyImpact();
          setState(() {
            _showSplitEditor = true;
            _splitError =
                'Percentages must add up to 100% (currently $pctSum%).';
          });
          return;
        }
        splits = splitPercentPaise(amountPaise, pctMap);
      } else {
        final exactMap = {
          for (final id in memberIds) id: _exactPaise[id] ?? 0,
        };
        final exactSum = exactMap.values.fold(0, (a, b) => a + b);
        if (exactSum != amountPaise) {
          HapticFeedback.heavyImpact();
          setState(() {
            _showSplitEditor = true;
            _splitError =
                'Exact split (${formatINR(exactSum)}) must equal ${formatINR(amountPaise)}.';
          });
          return;
        }
        splits = exactMap;
      }
    }

    HapticFeedback.mediumImpact();
    final renderBox =
        _amountKey.currentContext?.findRenderObject() as RenderBox?;
    final originRect = renderBox != null && renderBox.hasSize
        ? renderBox.localToGlobal(Offset.zero) & renderBox.size
        : null;

    final note = _noteController.text.trim();
    final edit = widget.editingExpense;

    final expense = Expense(
      id: edit?.id ?? 'exp-${DateTime.now().microsecondsSinceEpoch}',
      space: _space,
      tripId: _space == SpaceType.trip ? _tripId : null,
      title: note.isEmpty ? _category.label : note,
      category: _category,
      amountPaise: amountPaise,
      payerName: _payerName,
      payerMemberId: payerMemberId,
      createdAtUtc: edit?.createdAtUtc ?? DateTime.now().toUtc(),
      source: edit?.source ?? ExpenseSource.app,
      splitMode: _splitMode,
      splits: splits,
    );

    widget.onSubmitted(
      AddExpenseResult(
        expense: expense,
        originRect: originRect,
        isEdit: edit != null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final trip = _space == SpaceType.trip ? widget.store.tripById(_tripId) : null;
    final payers = _payerChoices();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: GlassSurface(
        strong: true,
        blurSigma: 12,
        useBlur: _sheetSettled,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: kc.inkSubtle.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),

              // Header + Space Pill + Close
              Row(
                children: [
                  Text(
                    widget.editingExpense != null ? 'Edit expense' : 'New expense',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: kc.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _miniSpaceChip(SpaceType.personal, 'Me', kc),
                          const SizedBox(width: 4),
                          _miniSpaceChip(SpaceType.family, 'Family', kc),
                          if (widget.store.trips.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            _miniSpaceChip(
                              SpaceType.trip,
                              trip?.name ?? widget.store.trips.first.name,
                              kc,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: kc.surfaceTonal,
                      foregroundColor: kc.ink,
                      minimumSize: const Size(36, 36),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Isolated Rolling Digit Display (rebuilds only on keypad taps)
              ValueListenableBuilder<String>(
                valueListenable: _rawInputNotifier,
                builder: (context, rawInput, _) {
                  return RepaintBoundary(
                    child: Container(
                      key: _amountKey,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: OdometerText(
                          text: formatKeypadInput(rawInput),
                          duration: const Duration(milliseconds: 120),
                          curve: Curves.easeOutQuart,
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.4,
                            color: kc.ink,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Quick Note Field
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 270),
                child: TextField(
                  controller: _noteController,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 40,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: kc.ink,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: kc.surfaceTonal,
                    hintText: 'Add a note (e.g. Auto to metro)',
                    hintStyle: TextStyle(color: kc.inkSubtle, fontSize: 13),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

              // Optional Payer / Split Strip for Family & Trip
              if (payers.length > 1) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Paid by:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: kc.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: payers.map((name) {
                            final active = name == _payerName;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _payerName = name);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active ? kc.primarySoft : kc.surfaceTonal,
                                    borderRadius: BorderRadius.circular(999),
                                    border: active
                                        ? Border.all(color: kc.primary, width: 1)
                                        : null,
                                  ),
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: active ? kc.primary : kc.inkMuted,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    if (trip != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: kc.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _showSplitEditor = !_showSplitEditor);
                        },
                        icon: const Icon(Icons.call_split_rounded, size: 16),
                        label: Text(
                          _splitMode.label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              // Expandable Trip Split Editor (Equal / Exact / Percent)
              if (trip != null && _showSplitEditor) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kc.surfaceTonal,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: SplitMode.values.map((mode) {
                          final active = _splitMode == mode;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _splitMode = mode;
                                  _splitError = null;
                                  if (mode == SplitMode.percent) {
                                    _syncDefaultPercents();
                                  }
                                });
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(
                                  color: active ? kc.surface : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  mode.label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: active ? kc.ink : kc.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      if (_splitError != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: kc.dangerSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: kc.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: kc.danger,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _splitError!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: kc.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      ...trip.members.map((m) {
                        final selected = _selectedMemberIds.contains(m.id);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Checkbox(
                                visualDensity: VisualDensity.compact,
                                value: selected,
                                activeColor: kc.primary,
                                onChanged: (val) {
                                  setState(() {
                                    _splitError = null;
                                    if (val == true) {
                                      _selectedMemberIds.add(m.id);
                                    } else if (_selectedMemberIds.length > 1) {
                                      _selectedMemberIds.remove(m.id);
                                    }
                                    _syncDefaultPercents();
                                  });
                                },
                              ),
                              Expanded(
                                child: Text(
                                  m.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: kc.ink,
                                  ),
                                ),
                              ),
                              if (selected && _splitMode == SplitMode.equal)
                                ValueListenableBuilder<String>(
                                  valueListenable: _rawInputNotifier,
                                  builder: (context, raw, _) {
                                    final totalPaise = parseRupeesToPaise(raw);
                                    return Text(
                                      _selectedMemberIds.isEmpty
                                          ? '₹0'
                                          : formatINR(
                                              totalPaise ~/
                                                  _selectedMemberIds.length,
                                            ),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: kc.inkMuted,
                                      ),
                                    );
                                  },
                                ),
                              if (selected && _splitMode == SplitMode.percent)
                                SizedBox(
                                  width: 68,
                                  child: TextField(
                                    controller: _percentControllers[m.id],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: kc.ink,
                                    ),
                                    decoration: const InputDecoration(
                                      suffixText: '%',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      _percents[m.id] = int.tryParse(v) ?? 0;
                                      if (_splitError != null) {
                                        setState(() => _splitError = null);
                                      }
                                    },
                                  ),
                                ),
                              if (selected && _splitMode == SplitMode.exact)
                                SizedBox(
                                  width: 86,
                                  child: TextField(
                                    controller: _exactControllers[m.id],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: kc.ink,
                                    ),
                                    decoration: const InputDecoration(
                                      prefixText: '₹',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      _exactPaise[m.id] =
                                          parseRupeesToPaise(v);
                                      if (_splitError != null) {
                                        setState(() => _splitError = null);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Category Icon Chips
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ExpenseCategory.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = ExpenseCategory.values[index];
                    final active = cat == _category;
                    return LiquidTap(
                      borderRadius: BorderRadius.circular(18),
                      pressScale: 0.94,
                      onTap: () => setState(() => _category = cat),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: active ? kc.primary : kc.surfaceTonal,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                cat.icon,
                                size: 16,
                                color: active ? kc.primaryFg : cat.color,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                cat.label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: active ? kc.primaryFg : kc.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 14),

              // Large Tactile Number Pad
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 2.05,
                children: const [
                  '1', '2', '3',
                  '4', '5', '6',
                  '7', '8', '9',
                  '.', '0', 'back',
                ]
                    .map((key) => _KeypadButton(
                          label: key,
                          onTap: () => _onKeyTap(key),
                        ))
                    .toList(),
              ),

              const SizedBox(height: 14),

              // Prominent Save Pill Button (rebuilds only enabled state via ValueListenableBuilder)
              ValueListenableBuilder<String>(
                valueListenable: _rawInputNotifier,
                builder: (context, rawInput, _) {
                  final canSave = parseRupeesToPaise(rawInput) > 0;
                  return SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kc.primary,
                        foregroundColor: kc.primaryFg,
                        disabledBackgroundColor:
                            kc.primary.withValues(alpha: 0.35),
                        disabledForegroundColor:
                            kc.primaryFg.withValues(alpha: 0.7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      onPressed: canSave ? _save : null,
                      icon: const Icon(Icons.check_rounded, size: 22),
                      label: Text(
                        widget.editingExpense != null
                            ? 'Update expense'
                            : 'Save expense',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniSpaceChip(SpaceType type, String label, KhataColors kc) {
    final active = _space == type;
    final hasMultiTrips = type == SpaceType.trip && widget.store.trips.length > 1;
    return LiquidTap(
      borderRadius: BorderRadius.circular(999),
      pressScale: 0.94,
      onTap: () async {
        if (hasMultiTrips && _space == SpaceType.trip) {
          final picked = await showMenu<String>(
            context: context,
            color: kc.surface,
            position: const RelativeRect.fromLTRB(120, 260, 40, 0),
            items: widget.store.trips
                .map(
                  (t) => PopupMenuItem<String>(
                    value: t.id,
                    child: Text(t.name),
                  ),
                )
                .toList(),
          );
          if (picked != null && mounted) {
            setState(() {
              _tripId = picked;
              final trip = widget.store.tripById(picked);
              _selectedMemberIds = trip?.members.map((m) => m.id).toSet() ?? {};
              _syncDefaultPercents();
              _syncSplitControllers();
              final choices = _payerChoices();
              if (!choices.contains(_payerName)) _payerName = choices.first;
            });
          }
          return;
        }

        setState(() {
          _space = type;
          _splitError = null;
          if (type == SpaceType.trip) {
            _tripId ??= widget.store.trips.firstOrNull?.id;
            final trip = widget.store.tripById(_tripId);
            _selectedMemberIds = trip?.members.map((m) => m.id).toSet() ?? {};
            _syncDefaultPercents();
            _syncSplitControllers();
          }
          final choices = _payerChoices();
          if (!choices.contains(_payerName)) _payerName = choices.first;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? kc.primarySoft : kc.surfaceTonal,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: active ? kc.primary : kc.inkMuted,
              ),
            ),
            if (hasMultiTrips) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 13,
                color: active ? kc.primary : kc.inkMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final isBack = widgetLabelIsBack(label);

    return LiquidTap(
      borderRadius: BorderRadius.circular(20),
      pressScale: 0.94,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: kc.keyBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: isBack
              ? Icon(Icons.backspace_outlined, color: kc.ink, size: 22)
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: kc.ink,
                  ),
                ),
        ),
      ),
    );
  }

  static bool widgetLabelIsBack(String label) => label == 'back';
}
