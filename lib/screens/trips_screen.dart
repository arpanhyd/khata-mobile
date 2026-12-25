import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../widgets/glass_surface.dart';
import '../widgets/odometer_text.dart';

class TripsScreen extends StatelessWidget {
  const TripsScreen({
    super.key,
    required this.store,
    required this.onJumpToTripHome,
  });

  final KhataStore store;
  final ValueChanged<String> onJumpToTripHome;

  void _createTripDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final budgetCtrl = TextEditingController(text: '20000');
    final friendsCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final kc = ctx.khata;
        return AlertDialog(
          backgroundColor: kc.surface,
          title: const Text('New trip'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Trip name',
                  hintText: 'e.g. Manali Weekend',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: budgetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixText: '₹ ',
                  labelText: 'Trip budget',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: friendsCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Friends (comma-separated)',
                  hintText: 'e.g. Aarav, Priya, Kabir',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final budget = parseRupeesToPaise(budgetCtrl.text);
                final friends = friendsCtrl.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                store.createTrip(
                  name: name,
                  budgetPaise: budget > 0 ? budget : 2000000,
                  friendNames: friends,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  void _addFriendDialog(BuildContext context, Trip trip) {
    final nameCtrl = TextEditingController();
    final upiCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final kc = ctx.khata;
        return AlertDialog(
          backgroundColor: kc.surface,
          title: Text('Add friend to ${trip.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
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
                controller: upiCtrl,
                decoration: const InputDecoration(
                  labelText: 'UPI ID (optional)',
                  hintText: 'e.g. vikram@okaxis',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
                if (nameCtrl.text.trim().isEmpty) return;
                store.addTripFriend(
                  trip.id,
                  name: nameCtrl.text,
                  upiId: upiCtrl.text,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Add friend'),
            ),
          ],
        );
      },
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
    final ctrl = TextEditingController(text: member.upiId);
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final kc = ctx.khata;
        return AlertDialog(
          backgroundColor: kc.surface,
          title: Text('${member.name}\'s UPI ID'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'name@okaxis / name@oksbi',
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
                store.updateTripFriendUpi(trip.id, member.id, ctrl.text);
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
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
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: kc.ink,
                      ),
                    ),
                    Text(
                      'Split with friends, even without an account',
                      style: TextStyle(fontSize: 13, color: kc.inkMuted),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: kc.surface,
                  foregroundColor: kc.ink,
                ),
                onPressed: () => _createTripDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Trip'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Trip Switcher Chips
          if (store.trips.length > 1) ...[
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: store.trips.map((t) {
                  final active = t.id == trip?.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t.name),
                      selected: active,
                      selectedColor: kc.primary,
                      backgroundColor: kc.surface,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: active ? kc.primaryFg : kc.ink,
                      ),
                      side: active ? BorderSide.none : BorderSide(color: kc.surfaceBorder),
                      shape: const StadiumBorder(),
                      onSelected: (_) => store.setActiveTrip(t.id),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],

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
          else ...[
            _buildActiveTripCard(context, trip, kc),
          ],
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
    final balances = store.computeTripBalances(trip.id);
    final settlements = store.tripSettlements(trip.id);
    final selfBal = store.selfNetBalancePaise(trip.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Glass Trip Summary Hero
        GlassSurface(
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
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: kc.ink,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: kc.primarySoft,
                      foregroundColor: kc.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      final inviteText =
                          'Join my Khata trip "${trip.name}"! Code: ${trip.inviteCode} (Total so far: ${formatINR(total)})';
                      Clipboard.setData(ClipboardData(text: inviteText));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Invite copied: ${trip.inviteCode}'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: const Text('Invite'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OdometerText(
                text: formatINR(total),
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: kc.ink,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    selfBal == 0
                        ? 'All settled up!'
                        : selfBal > 0
                            ? 'You get back ${formatINR(selfBal)}'
                            : 'You owe ${formatINR(-selfBal)}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: selfBal >= 0 ? kc.primary : kc.danger,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => onJumpToTripHome(trip.id),
                    child: const Text('View expenses →'),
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
            Text(
              'FRIENDS (TAP TO SET UPI)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: kc.inkSubtle,
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => _addFriendDialog(context, trip),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              label: const Text('Add friend'),
            ),
          ],
        ),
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

            return GestureDetector(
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
                Text(
                  'Everyone is completely settled up!',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: kc.ink,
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
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kc.primary,
                        side: BorderSide(color: kc.primary),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () =>
                          _payViaUpi(context, trip, toMember, s.amountPaise),
                      child: const Text('UPI'),
                    ),
                  const SizedBox(width: 6),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: kc.primary,
                      foregroundColor: kc.primaryFg,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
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
                    child: const Text('Settle'),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
