// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';

enum ExpenseCategory {
  food('Food', Icons.restaurant_rounded, Color(0xFFD96E24)),
  auto('Auto', Icons.local_taxi_rounded, Color(0xFF0B7A6E)),
  groceries('Groceries', Icons.shopping_basket_rounded, Color(0xFF2D8A4E)),
  bills('Bills', Icons.bolt_rounded, Color(0xFF3468B2)),
  shopping('Shopping', Icons.shopping_bag_rounded, Color(0xFFB0496A)),
  health('Health', Icons.medical_services_rounded, Color(0xFFC64141)),
  travel('Travel', Icons.flight_rounded, Color(0xFF1C7A8C)),
  fun('Fun', Icons.movie_rounded, Color(0xFF8C6034));

  const ExpenseCategory(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  Color get softBg => color.withValues(alpha: 0.14);

  static ExpenseCategory fromName(String? name) {
    return ExpenseCategory.values.firstWhere(
      (e) => e.name == name,
      orElse: () => ExpenseCategory.food,
    );
  }
}

enum SpaceType {
  personal('Personal', 'Me'),
  family('Family', 'Family'),
  trip('Trip', 'Trip');

  const SpaceType(this.label, this.shortLabel);
  final String label;
  final String shortLabel;

  static SpaceType fromName(String? name) {
    return SpaceType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => SpaceType.personal,
    );
  }
}

enum SplitMode {
  equal('Equal'),
  exact('Exact'),
  percent('Percent');

  const SplitMode(this.label);
  final String label;

  static SplitMode fromName(String? name) {
    return SplitMode.values.firstWhere(
      (e) => e.name == name,
      orElse: () => SplitMode.equal,
    );
  }
}

enum ExpenseSource {
  app,
  smart,
  auto;

  static ExpenseSource fromName(String? name) => switch (name) {
        'smart' => ExpenseSource.smart,
        'auto' => ExpenseSource.auto,
        _ => ExpenseSource.app,
      };
}

class TripMember {
  const TripMember({
    required this.id,
    required this.name,
    this.upiId = '',
    this.isSelf = false,
  });

  final String id;
  final String name;
  final String upiId;
  final bool isSelf;

  TripMember copyWith({
    String? id,
    String? name,
    String? upiId,
    bool? isSelf,
  }) =>
      TripMember(
        id: id ?? this.id,
        name: name ?? this.name,
        upiId: upiId ?? this.upiId,
        isSelf: isSelf ?? this.isSelf,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'upiId': upiId,
        'isSelf': isSelf,
      };

  factory TripMember.fromJson(Map<String, dynamic> json) => TripMember(
        id: json['id'] as String,
        name: json['name'] as String,
        upiId: (json['upiId'] as String?) ?? '',
        isSelf: (json['isSelf'] as bool?) ?? false,
      );
}

class Trip {
  const Trip({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.budgetPaise,
    required this.members,
    required this.createdAtIso,
  });

  final String id;
  final String name;
  final String inviteCode;
  final int budgetPaise;
  final List<TripMember> members;
  final String createdAtIso;

  Trip copyWith({
    String? id,
    String? name,
    String? inviteCode,
    int? budgetPaise,
    List<TripMember>? members,
    String? createdAtIso,
  }) =>
      Trip(
        id: id ?? this.id,
        name: name ?? this.name,
        inviteCode: inviteCode ?? this.inviteCode,
        budgetPaise: budgetPaise ?? this.budgetPaise,
        members: members ?? this.members,
        createdAtIso: createdAtIso ?? this.createdAtIso,
      );

  String memberName(String memberId) {
    final found = members.where((m) => m.id == memberId).firstOrNull;
    return found?.name ?? 'Friend';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'inviteCode': inviteCode,
        'budgetPaise': budgetPaise,
        'members': members.map((m) => m.toJson()).toList(),
        'createdAtIso': createdAtIso,
      };

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
        id: json['id'] as String,
        name: json['name'] as String,
        inviteCode: (json['inviteCode'] as String?) ?? 'KHATA-TRIP',
        budgetPaise: (json['budgetPaise'] as int?) ?? 2000000,
        members: ((json['members'] as List<dynamic>?) ?? [])
            .map((e) => TripMember.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAtIso: (json['createdAtIso'] as String?) ??
            DateTime.now().toUtc().toIso8601String(),
      );
}

class Expense {
  const Expense({
    required this.id,
    required this.space,
    this.tripId,
    required this.title,
    required this.category,
    required this.amountPaise,
    required this.payerName,
    this.payerMemberId,
    required this.createdAtUtc,
    this.source = ExpenseSource.app,
    this.splitMode = SplitMode.equal,
    this.splits = const {},
    this.isSettlement = false,
  });

  final String id;
  final SpaceType space;
  final String? tripId;
  final String title;
  final ExpenseCategory category;
  final int amountPaise;
  final String payerName;
  final String? payerMemberId;
  final DateTime createdAtUtc;
  final ExpenseSource source;
  final SplitMode splitMode;

  /// Map of TripMember.id -> share in integer paise. Sum equals amountPaise for trip expenses.
  final Map<String, int> splits;
  final bool isSettlement;

  Expense copyWith({
    String? id,
    SpaceType? space,
    String? tripId,
    String? title,
    ExpenseCategory? category,
    int? amountPaise,
    String? payerName,
    String? payerMemberId,
    DateTime? createdAtUtc,
    ExpenseSource? source,
    SplitMode? splitMode,
    Map<String, int>? splits,
    bool? isSettlement,
  }) =>
      Expense(
        id: id ?? this.id,
        space: space ?? this.space,
        tripId: tripId ?? this.tripId,
        title: title ?? this.title,
        category: category ?? this.category,
        amountPaise: amountPaise ?? this.amountPaise,
        payerName: payerName ?? this.payerName,
        payerMemberId: payerMemberId ?? this.payerMemberId,
        createdAtUtc: createdAtUtc ?? this.createdAtUtc,
        source: source ?? this.source,
        splitMode: splitMode ?? this.splitMode,
        splits: splits ?? this.splits,
        isSettlement: isSettlement ?? this.isSettlement,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'space': space.name,
        'tripId': tripId,
        'title': title,
        'category': category.name,
        'amountPaise': amountPaise,
        'payerName': payerName,
        'payerMemberId': payerMemberId,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'source': source.name,
        'splitMode': splitMode.name,
        'splits': splits,
        'isSettlement': isSettlement,
      };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        space: SpaceType.fromName(json['space'] as String?),
        tripId: json['tripId'] as String?,
        title: json['title'] as String,
        category: ExpenseCategory.fromName(json['category'] as String?),
        amountPaise: json['amountPaise'] as int,
        payerName: (json['payerName'] as String?) ?? 'You',
        payerMemberId: json['payerMemberId'] as String?,
        createdAtUtc: DateTime.parse(json['createdAtUtc'] as String).toUtc(),
        source: ExpenseSource.fromName(json['source'] as String?),
        splitMode: SplitMode.fromName(json['splitMode'] as String?),
        splits: ((json['splits'] as Map<String, dynamic>?) ?? {}).map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        ),
        isSettlement: (json['isSettlement'] as bool?) ?? false,
      );
}

class SmartChatMessage {
  const SmartChatMessage({
    required this.text,
    required this.isUser,
    this.badge,
  });

  final String text;
  final bool isUser;
  final String? badge;
}

/// Pending draft stored when a plain-English entry is missing amount/person/trip.
class PendingSmartDraft {
  const PendingSmartDraft({
    this.amountPaise,
    this.title,
    this.category,
    this.space,
    this.tripId,
    this.payerName,
    this.splitNames = const [],
    required this.missingField,
  });

  final int? amountPaise;
  final String? title;
  final ExpenseCategory? category;
  final SpaceType? space;
  final String? tripId;
  final String? payerName;
  final List<String> splitNames;
  final String missingField; // 'amount' | 'trip' | 'payer'
}
