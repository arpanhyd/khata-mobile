// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import '../models/models.dart';

List<String> seedFamilyMembers() => ['You', 'Mom', 'Dad'];

Map<ExpenseCategory, int> seedFamilyBudgets() => {
      ExpenseCategory.groceries: 1800000, // ₹18,000
      ExpenseCategory.bills: 1000000, // ₹10,000
      ExpenseCategory.food: 800000, // ₹8,000
      ExpenseCategory.health: 600000, // ₹6,000
      ExpenseCategory.auto: 400000, // ₹4,000
      ExpenseCategory.shopping: 800000, // ₹8,000
      ExpenseCategory.travel: 400000, // ₹4,000
      ExpenseCategory.fun: 200000, // ₹2,000
    };
