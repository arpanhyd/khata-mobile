// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';

Future<void> showCreateTripDialog(BuildContext context, KhataStore store) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CreateTripDialog(
      onCreate: (name, budget, friends) {
        store.createTrip(
          name: name,
          budgetPaise: budget,
          friendNames: friends,
        );
      },
    ),
  );
}

Future<void> showEditTripDialog(
  BuildContext context,
  KhataStore store,
  Trip trip,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _EditTripDialog(
      trip: trip,
      onSave: (name, budgetPaise) {
        store.updateTrip(trip.id, name: name, budgetPaise: budgetPaise);
      },
    ),
  );
}

Future<void> showDeleteTripDialog(
  BuildContext context,
  KhataStore store,
  Trip trip,
) {
  final expenseCount =
      store.expensesForSpace(SpaceType.trip, tripId: trip.id).length;
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final kc = ctx.khata;
      return AlertDialog(
        backgroundColor: kc.surface,
        title: Text('Delete "${trip.name}"?'),
        content: Text(
          expenseCount == 0
              ? 'This will remove this trip and its member list.'
              : 'This will permanently delete this trip and its $expenseCount expense${expenseCount == 1 ? '' : 's'}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kc.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              store.deleteTrip(trip.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted trip "${trip.name}"')),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
}

class _CreateTripDialog extends StatefulWidget {
  const _CreateTripDialog({required this.onCreate});

  final void Function(String name, int budgetPaise, List<String> friends)
      onCreate;

  @override
  State<_CreateTripDialog> createState() => _CreateTripDialogState();
}

class _CreateTripDialogState extends State<_CreateTripDialog> {
  final _nameCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController(text: '20000');
  final _friendsCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    _friendsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return AlertDialog(
      backgroundColor: kc.surface,
      title: const Text('New trip'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Trip name',
                hintText: 'e.g. Manali Weekend',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _budgetCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Trip budget',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _friendsCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Friends (comma-separated)',
                hintText: 'e.g. Aarav, Priya, Kabir',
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
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            final budget = parseRupeesToPaise(_budgetCtrl.text);
            final friends = _friendsCtrl.text
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
            widget.onCreate(
              name,
              budget > 0 ? budget : 2000000,
              friends,
            );
            Navigator.pop(context);
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _EditTripDialog extends StatefulWidget {
  const _EditTripDialog({
    required this.trip,
    required this.onSave,
  });

  final Trip trip;
  final void Function(String name, int budgetPaise) onSave;

  @override
  State<_EditTripDialog> createState() => _EditTripDialogState();
}

class _EditTripDialogState extends State<_EditTripDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _budgetCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.trip.name);
    final rupees = widget.trip.budgetPaise ~/ 100;
    final rem = widget.trip.budgetPaise % 100;
    _budgetCtrl = TextEditingController(
      text: rem == 0 ? '$rupees' : '$rupees.${rem.toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    return AlertDialog(
      backgroundColor: kc.surface,
      title: const Text('Edit trip & budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Trip name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _budgetCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Trip budget',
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
            final name = _nameCtrl.text.trim();
            final budget = parseRupeesToPaise(_budgetCtrl.text);
            widget.onSave(
              name.isEmpty ? widget.trip.name : name,
              budget > 0 ? budget : widget.trip.budgetPaise,
            );
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
