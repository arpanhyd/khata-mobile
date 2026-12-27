// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import 'glass_surface.dart';
import 'liquid_tap.dart';

/// Compact Trip dropdown button shown in the dedicated trip selector bar
/// on Home (when Trip space is active) and at the top of TripsScreen.
class TripDropdownBar extends StatelessWidget {
  const TripDropdownBar({
    super.key,
    required this.store,
    required this.onTap,
    this.compact = false,
  });

  final KhataStore store;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final trip = store.activeTrip;
    final total = trip == null
        ? 0
        : store.monthTotalPaise(SpaceType.trip, tripId: trip.id);
    final tripCount = store.trips.length;

    return LiquidTap(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: compact ? 9 : 11,
        ),
        decoration: BoxDecoration(
          color: kc.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kc.surfaceBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: kc.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.flight_takeoff_rounded,
                size: 16,
                color: kc.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trip?.name ?? 'Create your first trip',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: kc.ink,
                    ),
                  ),
                  Text(
                    trip == null
                        ? 'Tap to add a trip'
                        : '${trip.members.length} members · ${formatINR(total)} / ${formatINR(trip.budgetPaise)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: kc.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: kc.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tripCount > 1 ? 'All ($tripCount)' : 'Switch',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: kc.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: kc.primary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a frosted glass dropdown sheet listing all trips with spend, budget,
/// edit, delete, and "+ New trip" actions.
Future<void> showTripPickerSheet(
  BuildContext context, {
  required KhataStore store,
  required ValueChanged<Trip> onSelectTrip,
  required VoidCallback onCreateTrip,
  required ValueChanged<Trip> onEditTrip,
  required ValueChanged<Trip> onDeleteTrip,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.khata.scrim,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 220),
      reverseDuration: Duration(milliseconds: 160),
    ),
    builder: (ctx) => _TripPickerSheet(
      store: store,
      onSelectTrip: (t) {
        Navigator.pop(ctx);
        onSelectTrip(t);
      },
      onCreateTrip: () {
        Navigator.pop(ctx);
        onCreateTrip();
      },
      onEditTrip: (t) {
        Navigator.pop(ctx);
        onEditTrip(t);
      },
      onDeleteTrip: (t) {
        Navigator.pop(ctx);
        onDeleteTrip(t);
      },
    ),
  );
}

class _TripPickerSheet extends StatefulWidget {
  const _TripPickerSheet({
    required this.store,
    required this.onSelectTrip,
    required this.onCreateTrip,
    required this.onEditTrip,
    required this.onDeleteTrip,
  });

  final KhataStore store;
  final ValueChanged<Trip> onSelectTrip;
  final VoidCallback onCreateTrip;
  final ValueChanged<Trip> onEditTrip;
  final ValueChanged<Trip> onDeleteTrip;

  @override
  State<_TripPickerSheet> createState() => _TripPickerSheetState();
}

class _TripPickerSheetState extends State<_TripPickerSheet> {
  Animation<double>? _routeAnimation;
  bool _settled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnimation) {
      _routeAnimation?.removeStatusListener(_onStatus);
      _routeAnimation = anim;
      if (anim == null || anim.status == AnimationStatus.completed) {
        _settled = true;
      } else {
        _settled = false;
        anim.addStatusListener(_onStatus);
      }
    }
  }

  void _onStatus(AnimationStatus status) {
    final s = status == AnimationStatus.completed;
    if (s != _settled && mounted) setState(() => _settled = s);
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final trips = widget.store.trips;
    final activeId = widget.store.activeTripId;
    final maxH = MediaQuery.sizeOf(context).height * 0.68;

    return GlassSurface(
      strong: true,
      blurSigma: 12,
      useBlur: _settled,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: kc.inkSubtle.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Select a Trip (${trips.length})',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: kc.ink,
                    ),
                  ),
                ),
                LiquidTap(
                  borderRadius: BorderRadius.circular(999),
                  onTap: widget.onCreateTrip,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: kc.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 16, color: kc.primaryFg),
                        const SizedBox(width: 4),
                        Text(
                          'New trip',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: kc.primaryFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (trips.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  'No trips yet — tap "New trip" above to create one.',
                  style: TextStyle(color: kc.inkMuted, fontSize: 13.5),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: trips.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final trip = trips[index];
                    final selected = trip.id == activeId;
                    final spent = widget.store
                        .monthTotalPaise(SpaceType.trip, tripId: trip.id);

                    return LiquidTap(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => widget.onSelectTrip(trip),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? kc.primarySoft : kc.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? kc.primary : kc.surfaceBorder,
                            width: selected ? 1.3 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          trip.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: kc.ink,
                                          ),
                                        ),
                                      ),
                                      if (selected) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 16,
                                          color: kc.primary,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${trip.members.length} members · ${formatINR(spent)} / ${formatINR(trip.budgetPaise)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: kc.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit trip & budget',
                              onPressed: () => widget.onEditTrip(trip),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 19,
                                color: kc.inkMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete trip',
                              onPressed: () => widget.onDeleteTrip(trip),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: kc.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
