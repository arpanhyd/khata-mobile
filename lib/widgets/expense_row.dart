// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'liquid_tap.dart';

/// Solid, crisp, high-contrast expense row designed for smooth 60fps scrolling
/// on mid-range Android phones. Supports swipe-right to edit and swipe-left to delete.
class ExpenseRow extends StatelessWidget {
  const ExpenseRow({
    super.key,
    required this.expense,
    required this.highlighted,
    required this.onEdit,
    required this.onDelete,
  });

  final Expense expense;
  final bool highlighted;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final cat = expense.category;
    final timeStr = formatIstTime(expense.createdAtUtc);

    String subtitle = '$timeStr · ${expense.payerName}';
    if (expense.isSettlement) {
      subtitle += ' · Settlement';
    } else if (expense.splits.length > 1) {
      final sampleShare = expense.splits.values.first;
      final equalLabel = expense.splitMode == SplitMode.equal
          ? ' · ${formatINR(sampleShare)} each'
          : ' · ${expense.splitMode.label} split';
      subtitle += ' · Split ${expense.splits.length}$equalLabel';
    } else {
      subtitle += ' · ${cat.label}';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Dismissible(
          key: ValueKey('dismiss-${expense.id}'),
          background: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 20),
            color: kc.primary,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_rounded, color: kc.primaryFg, size: 19),
                const SizedBox(width: 6),
                Text(
                  'Edit',
                  style: TextStyle(
                    color: kc.primaryFg,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          secondaryBackground: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            color: kc.danger,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Delete',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.delete_outline_rounded, color: Colors.white, size: 20),
              ],
            ),
          ),
          confirmDismiss: (direction) async {
            if (direction == DismissDirection.startToEnd) {
              HapticFeedback.lightImpact();
              onEdit();
              return false;
            }
            HapticFeedback.mediumImpact();
            return true;
          },
          onDismissed: (_) => onDelete(),
          child: LiquidTap(
            borderRadius: BorderRadius.circular(22),
            pressScale: 0.98,
            deferInScroll: true,
            onTap: onEdit,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: highlighted ? kc.primarySoft : kc.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: highlighted
                      ? kc.primary.withValues(alpha: 0.4)
                      : kc.surfaceBorder,
                  width: 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: expense.isSettlement
                            ? kc.waSoft
                            : cat.softBg,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        expense.isSettlement
                            ? Icons.handshake_rounded
                            : cat.icon,
                        color: expense.isSettlement ? kc.wa : cat.color,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  expense.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KhataType.ui(
                                    fontSize: 14.5,
                                    weight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                    color: kc.ink,
                                  ),
                                ),
                              ),
                              if (expense.source == ExpenseSource.smart ||
                                  expense.source == ExpenseSource.auto) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: expense.source == ExpenseSource.auto
                                        ? kc.primarySoft
                                        : kc.waSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    expense.source == ExpenseSource.auto
                                        ? 'AUTO'
                                        : 'BOT',
                                    style: KhataType.mono(
                                      fontSize: 9,
                                      weight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: expense.source == ExpenseSource.auto
                                          ? kc.primary
                                          : kc.wa,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KhataType.ui(
                              fontSize: 12,
                              color: kc.inkMuted,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      formatINR(expense.amountPaise),
                      style: KhataType.amount(
                        fontSize: 15.5,
                        weight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: expense.isSettlement ? kc.wa : kc.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
