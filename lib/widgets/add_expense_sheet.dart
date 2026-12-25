import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import 'glass_surface.dart';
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

/// Frosted glass Add / Edit Expense bottom sheet with rolling digit display,
/// category icon chips, space/payer selector, trip split mode (equal/exact/percent),
/// and large tactile number pad with ripple and haptics.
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

  late String _rawInput;
  late ExpenseCategory _category;
  late SpaceType _space;
  String? _tripId;
  late String _payerName;
  SplitMode _splitMode = SplitMode.equal;
  late Set<String> _selectedMemberIds;
  final Map<String, int> _exactPaise = {};
  final Map<String, int> _percents = {};
  bool _showSplitEditor = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingExpense;
    if (edit != null) {
      final rupees = edit.amountPaise ~/ 100;
      final rem = edit.amountPaise % 100;
      _rawInput = rem == 0 ? '$rupees' : '$rupees.${rem.toString().padLeft(2, '0')}';
      _category = edit.category;
      _space = edit.space;
      _tripId = edit.tripId ?? widget.store.activeTripId;
      _payerName = edit.payerName;
      _splitMode = edit.splitMode;
      _noteController = TextEditingController(text: edit.title);
      _selectedMemberIds = edit.splits.keys.toSet();
      _exactPaise.addAll(edit.splits);
    } else {
      _rawInput = '0';
      _category = widget.initialCategory ??
          widget.store.activeCategoryFilter ??
          ExpenseCategory.food;
      _space = widget.store.activeSpace;
      _tripId = widget.store.activeTripId;
      _payerName = 'You';
      _noteController = TextEditingController();
      final trip = widget.store.tripById(_tripId);
      _selectedMemberIds = trip?.members.map((m) => m.id).toSet() ?? {};
    }
    _syncDefaultPercents();
  }

  void _syncDefaultPercents() {
    final ids = _selectedMemberIds.toList();
    if (ids.isEmpty) return;
    final base = 100 ~/ ids.length;
    final rem = 100 % ids.length;
    _percents.clear();
    for (var i = 0; i < ids.length; i++) {
      _percents[ids[i]] = base + (i < rem ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  int get _paise => parseRupeesToPaise(_rawInput);

  void _onKeyTap(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (key == 'back') {
        _rawInput = _rawInput.length <= 1
            ? '0'
            : _rawInput.substring(0, _rawInput.length - 1);
      } else if (key == '.') {
        if (!_rawInput.contains('.')) _rawInput += '.';
      } else {
        if (_rawInput == '0') {
          _rawInput = key;
        } else {
          final parts = _rawInput.split('.');
          if (parts.length > 1 && parts[1].length >= 2) return;
          if (parts.length == 1 && parts[0].length >= 7) return;
          _rawInput += key;
        }
      }
    });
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
    final amountPaise = _paise;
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Percentages must add up to 100% (currently $pctSum%).'),
            ),
          );
          return;
        }
        splits = splitPercentPaise(amountPaise, pctMap);
      } else {
        final exactMap = {
          for (final id in memberIds) id: _exactPaise[id] ?? 0,
        };
        final exactSum = exactMap.values.fold(0, (a, b) => a + b);
        if (exactSum != amountPaise) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Exact split (${formatINR(exactSum)}) must equal ${formatINR(amountPaise)}.',
              ),
            ),
          );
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
        blurSigma: 28,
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

              // Huge Rolling Digit Display
              Container(
                key: _amountKey,
                padding: const EdgeInsets.symmetric(vertical: 6),
                alignment: Alignment.center,
                child: OdometerText(
                  text: formatKeypadInput(_rawInput),
                  duration: const Duration(milliseconds: 260),
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                    color: kc.ink,
                    height: 1.1,
                  ),
                ),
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
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: kc.ink,
                                  ),
                                ),
                              ),
                              if (selected && _splitMode == SplitMode.equal)
                                Text(
                                  _selectedMemberIds.isEmpty
                                      ? '₹0'
                                      : formatINR(
                                          _paise ~/ _selectedMemberIds.length,
                                        ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: kc.inkMuted,
                                  ),
                                ),
                              if (selected && _splitMode == SplitMode.percent)
                                SizedBox(
                                  width: 64,
                                  child: TextFormField(
                                    initialValue: '${_percents[m.id] ?? 0}',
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
                                    onChanged: (v) =>
                                        _percents[m.id] = int.tryParse(v) ?? 0,
                                  ),
                                ),
                              if (selected && _splitMode == SplitMode.exact)
                                SizedBox(
                                  width: 82,
                                  child: TextFormField(
                                    initialValue:
                                        ((_exactPaise[m.id] ?? 0) ~/ 100)
                                            .toString(),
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
                                    onChanged: (v) => _exactPaise[m.id] =
                                        parseRupeesToPaise(v),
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
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _category = cat);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: active ? kc.primary : kc.surfaceTonal,
                          borderRadius: BorderRadius.circular(18),
                        ),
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
                ].map((key) => _KeypadButton(label: key, onTap: () => _onKeyTap(key))).toList(),
              ),

              const SizedBox(height: 14),

              // Prominent Save Pill Button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: kc.primary,
                    foregroundColor: kc.primaryFg,
                    disabledBackgroundColor: kc.primary.withValues(alpha: 0.35),
                    disabledForegroundColor: kc.primaryFg.withValues(alpha: 0.7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  onPressed: _paise > 0 ? _save : null,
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniSpaceChip(SpaceType type, String label, KhataColors kc) {
    final active = _space == type;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _space = type;
          if (type == SpaceType.trip) {
            _tripId ??= widget.store.trips.firstOrNull?.id;
            final trip = widget.store.tripById(_tripId);
            _selectedMemberIds = trip?.members.map((m) => m.id).toSet() ?? {};
            _syncDefaultPercents();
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
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: active ? kc.primary : kc.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _KeypadButton extends StatefulWidget {
  const _KeypadButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_KeypadButton> createState() => _KeypadButtonState();
}

class _KeypadButtonState extends State<_KeypadButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final isBack = widget.label == 'back';

    return AnimatedScale(
      scale: _pressed ? 0.92 : 1.0,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOutCubic,
      child: Material(
        color: kc.keyBg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: Center(
            child: isBack
                ? Icon(Icons.backspace_outlined, color: kc.ink, size: 22)
                : Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: kc.ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
