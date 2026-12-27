// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../widgets/budget_ring.dart';
import '../widgets/glass_surface.dart';
import '../widgets/liquid_tap.dart';
import '../widgets/odometer_text.dart';
import '../widgets/trip_dialogs.dart';
import '../widgets/trip_picker_sheet.dart';

class TripsScreen extends StatelessWidget {
  const TripsScreen({
    super.key,
    required this.store,
    required this.onJumpToTripHome,
  });

  final KhataStore store;
  final ValueChanged<String> onJumpToTripHome;

  void _openTripPicker(BuildContext context) {
    showTripPickerSheet(
      context,
      store: store,
      onSelectTrip: (t) => store.setActiveTrip(t.id),
      onCreateTrip: () => showCreateTripDialog(context, store),
      onEditTrip: (t) => showEditTripDialog(context, store, t),
      onDeleteTrip: (t) => showDeleteTripDialog(context, store, t),
    );
  }

  void _addFriendDialog(BuildContext context, Trip trip) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddFriendDialog(
        tripName: trip.name,
        onAdd: (name, upi) => store.addTripFriend(
          trip.id,
          name: name,
          upiId: upi,
        ),
      ),
    );
  }

  Future<void> _payViaUpi(
    BuildContext context,
    Trip trip,
    TripMember toMember,
    int amountPaise,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (toMember.upiId.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Add ${toMember.name}\'s UPI ID first (tap their chip above).',
          ),
        ),
      );
      return;
    }

    final uri = buildUpiUri(
      upiId: toMember.upiId,
      payeeName: toMember.name,
      amountPaise: amountPaise,
      note: 'Khata ${trip.name} settle-up',
    );

    await Clipboard.setData(ClipboardData(text: uri.toString()));
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!launched) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'UPI link copied! Open GPay/PhonePe to pay ${toMember.name} ${formatINR(amountPaise)}.',
          ),
        ),
      );
    }
  }

  void _editFriendUpiDialog(BuildContext context, Trip trip, TripMember member) {
    showDialog<void>(
      context: context,
      builder: (_) => _EditFriendUpiDialog(
        memberName: member.name,
        initialUpi: member.upiId,
        onSave: (upi) => store.updateTripFriendUpi(trip.id, member.id, upi),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final trip = store.activeTrip;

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
                      'Trips & Splits',
                      style: KhataType.display(
                        fontSize: 32,
                        color: kc.ink,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Split with friends, even without an account',
                      style: KhataType.ui(
                        fontSize: 12.5,
                        weight: FontWeight.w500,
                        color: kc.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              LiquidTap(
                borderRadius: BorderRadius.circular(999),
                onTap: () => showCreateTripDialog(context, store),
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
                      Icon(Icons.add_rounded, size: 18, color: kc.ink),
                      const SizedBox(width: 4),
                      Text(
                        'Trip',
                        style: KhataType.ui(
                          fontSize: 13,
                          weight: FontWeight.w700,
                          color: kc.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dedicated Trip Dropdown Selector (scales cleanly to any number of trips)
          TripDropdownBar(
            store: store,
            onTap: () => _openTripPicker(context),
          ),
          const SizedBox(height: 12),

          if (trip == null)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: kc.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: kc.surfaceBorder),
              ),
              child: const Center(
                child: Text('No trips yet — tap + Trip to create one.'),
              ),
            )
          else
            _buildActiveTripCard(context, trip, kc),
        ],
      ),
    );
  }

  Widget _buildActiveTripCard(
    BuildContext context,
    Trip trip,
    KhataColors kc,
  ) {
    final total = store.monthTotalPaise(SpaceType.trip, tripId: trip.id);
    final budgetPct =
        trip.budgetPaise > 0 ? (total * 100) ~/ trip.budgetPaise : 0;
    final balances = store.computeTripBalances(trip.id);
    final settlements = store.tripSettlements(trip.id);
    final selfBal = store.selfNetBalancePaise(trip.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Trip Summary Hero with BudgetRing + Edit/Delete controls
        GlassSurface(
          useBlur: false,
          borderRadius: BorderRadius.circular(30),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trip.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: kc.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  LiquidTap(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      final inviteText =
                          'Join my Khata trip "${trip.name}"! Code: ${trip.inviteCode} (Total so far: ${formatINR(total)})';
                      Clipboard.setData(ClipboardData(text: inviteText));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Invite copied: ${trip.inviteCode}'),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: kc.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.link_rounded, size: 15, color: kc.primary),
                          const SizedBox(width: 4),
                          Text(
                            'Invite',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: kc.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    tooltip: 'Manage trip',
                    icon: Icon(Icons.more_vert_rounded, color: kc.inkMuted),
                    color: kc.surface,
                    onSelected: (action) {
                      if (action == 'edit') {
                        showEditTripDialog(context, store, trip);
                      } else if (action == 'delete') {
                        showDeleteTripDialog(context, store, trip);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18, color: kc.ink),
                            const SizedBox(width: 8),
                            const Text('Edit trip & budget'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 18, color: kc.danger),
                            const SizedBox(width: 8),
                            Text('Delete trip',
                                style: TextStyle(color: kc.danger)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: OdometerText(
                            text: formatINR(total),
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: kc.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () => showEditTripDialog(context, store, trip),
                          child: Text(
                            'of ${formatINR(trip.budgetPaise)} budget · tap to edit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: kc.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  BudgetRing(percent: budgetPct, size: 74, strokeWidth: 7),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selfBal == 0
                          ? 'All settled up!'
                          : selfBal > 0
                              ? 'You get back ${formatINR(selfBal)}'
                              : 'You owe ${formatINR(-selfBal)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: selfBal >= 0 ? kc.primary : kc.danger,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LiquidTap(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onJumpToTripHome(trip.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        'View expenses →',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: kc.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Members / Friends without Account
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'FRIENDS (TAP TO SET UPI)',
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
            LiquidTap(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _addFriendDialog(context, trip),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person_add_alt_1_rounded,
                        size: 16, color: kc.primary),
                    const SizedBox(width: 4),
                    Text(
                      'Add friend',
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
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: trip.members.map((m) {
            final net = balances[m.id] ?? 0;
            final netText = net == 0
                ? '₹0'
                : net > 0
                    ? '+${formatINR(net)}'
                    : formatINR(net);
            final netColor = net == 0
                ? kc.inkMuted
                : net > 0
                    ? kc.primary
                    : kc.danger;

            return LiquidTap(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _editFriendUpiDialog(context, trip, m),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: kc.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kc.surfaceBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          m.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: kc.ink,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          netText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: netColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Text(
                      m.upiId.isEmpty ? 'Tap to add UPI' : m.upiId,
                      style: TextStyle(fontSize: 10.5, color: kc.inkSubtle),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 18),

        // Simplified Settlements + UPI One-Tap Pay
        Text(
          'SETTLE UP SUGGESTIONS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: kc.inkSubtle,
          ),
        ),
        const SizedBox(height: 10),
        if (settlements.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: kc.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: kc.surfaceBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: kc.wa),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Everyone is completely settled up!',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: kc.ink,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...settlements.map((s) {
            final from = trip.memberName(s.fromMemberId);
            final toMember = trip.members
                .where((m) => m.id == s.toMemberId)
                .firstOrNull;
            final toName = toMember?.name ?? 'Friend';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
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
                      color: kc.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.swap_horiz_rounded, color: kc.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$from pays $toName',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: kc.ink,
                          ),
                        ),
                        Text(
                          formatINR(s.amountPaise),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: kc.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (toMember != null)
                    LiquidTap(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () =>
                          _payViaUpi(context, trip, toMember, s.amountPaise),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: kc.primary),
                        ),
                        child: Text(
                          'UPI',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: kc.primary,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  LiquidTap(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      store.recordSettlement(
                        tripId: trip.id,
                        fromMemberId: s.fromMemberId,
                        toMemberId: s.toMemberId,
                        amountPaise: s.amountPaise,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Marked ${formatINR(s.amountPaise)} settled ($from → $toName)',
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: kc.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Settle',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: kc.primaryFg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _AddFriendDialog extends StatefulWidget {
  const _AddFriendDialog({required this.tripName, required this.onAdd});

  final String tripName;
  final void Function(String name, String upi) onAdd;

  @override
  State<_AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<_AddFriendDialog> {
  final _nameCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return AlertDialog(
      backgroundColor: kc.surface,
      title: Text('Add friend to ${widget.tripName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Friend name (no account needed)',
                hintText: 'e.g. Vikram',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _upiCtrl,
              decoration: const InputDecoration(
                labelText: 'UPI ID (optional)',
                hintText: 'e.g. vikram@okaxis',
                border: OutlineInputBorder(),
              ),
            ),
          ],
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
            if (_nameCtrl.text.trim().isEmpty) return;
            widget.onAdd(_nameCtrl.text, _upiCtrl.text);
            Navigator.pop(context);
          },
          child: const Text('Add friend'),
        ),
      ],
    );
  }
}

class _EditFriendUpiDialog extends StatefulWidget {
  const _EditFriendUpiDialog({
    required this.memberName,
    required this.initialUpi,
    required this.onSave,
  });

  final String memberName;
  final String initialUpi;
  final ValueChanged<String> onSave;

  @override
  State<_EditFriendUpiDialog> createState() => _EditFriendUpiDialogState();
}

class _EditFriendUpiDialogState extends State<_EditFriendUpiDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialUpi);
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
      title: Text('${widget.memberName}\'s UPI ID'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'name@okaxis / name@oksbi',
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
            widget.onSave(_ctrl.text);
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
