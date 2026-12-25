import '../core/money.dart';
import '../models/models.dart';

const String kDefaultTripId = 'trip-goa';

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

List<Trip> seedTrips() {
  final now = DateTime.now().toUtc();
  return [
    Trip(
      id: kDefaultTripId,
      name: 'Goa Trip',
      inviteCode: 'KHATA-GOA26',
      budgetPaise: 3000000, // ₹30,000
      createdAtIso: now.subtract(const Duration(days: 6)).toIso8601String(),
      members: const [
        TripMember(id: 'm-you', name: 'You', upiId: '', isSelf: true),
        TripMember(id: 'm-rahul', name: 'Rahul', upiId: 'rahul@okaxis'),
        TripMember(id: 'm-sneha', name: 'Sneha', upiId: 'sneha@oksbi'),
      ],
    ),
  ];
}

List<Expense> seedExpenses() {
  final now = DateTime.now().toUtc();
  final goaIds = ['m-you', 'm-rahul', 'm-sneha'];

  return [
    // Personal
    Expense(
      id: 'p-1',
      space: SpaceType.personal,
      title: 'Auto to metro',
      category: ExpenseCategory.auto,
      amountPaise: 25000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(minutes: 45)),
      source: ExpenseSource.smart,
    ),
    Expense(
      id: 'p-2',
      space: SpaceType.personal,
      title: 'Filter coffee & poha',
      category: ExpenseCategory.food,
      amountPaise: 16500,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(hours: 2)),
    ),
    Expense(
      id: 'p-3',
      space: SpaceType.personal,
      title: 'Morning milk & eggs',
      category: ExpenseCategory.groceries,
      amountPaise: 12500,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(hours: 4)),
    ),
    Expense(
      id: 'p-4',
      space: SpaceType.personal,
      title: 'Swiggy dinner bowl',
      category: ExpenseCategory.food,
      amountPaise: 48000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 1)),
    ),
    Expense(
      id: 'p-5',
      space: SpaceType.personal,
      title: 'Pharmacy vitamins',
      category: ExpenseCategory.health,
      amountPaise: 62000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 5)),
    ),
    Expense(
      id: 'p-6',
      space: SpaceType.personal,
      title: 'Jio Fiber broadband',
      category: ExpenseCategory.bills,
      amountPaise: 117900,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 8)),
    ),
    Expense(
      id: 'p-7',
      space: SpaceType.personal,
      title: 'Winter hoodie',
      category: ExpenseCategory.shopping,
      amountPaise: 249900,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 3)),
    ),
    Expense(
      id: 'p-8',
      space: SpaceType.personal,
      title: 'Movie tickets × 2',
      category: ExpenseCategory.fun,
      amountPaise: 68000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 3, hours: 3)),
    ),
    Expense(
      id: 'p-9',
      space: SpaceType.personal,
      title: 'Metro card recharge',
      category: ExpenseCategory.auto,
      amountPaise: 50000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 5)),
    ),
    Expense(
      id: 'p-10',
      space: SpaceType.personal,
      title: 'Electricity bill',
      category: ExpenseCategory.bills,
      amountPaise: 325000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 7)),
    ),
    Expense(
      id: 'p-11',
      space: SpaceType.personal,
      title: 'Weekend biryani night',
      category: ExpenseCategory.food,
      amountPaise: 145000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 9)),
    ),

    // Family Space
    Expense(
      id: 'f-1',
      space: SpaceType.family,
      title: 'Vegetables & fruits',
      category: ExpenseCategory.groceries,
      amountPaise: 120000,
      payerName: 'Mom',
      createdAtUtc: now.subtract(const Duration(hours: 1, minutes: 20)),
      source: ExpenseSource.smart,
    ),
    Expense(
      id: 'f-2',
      space: SpaceType.family,
      title: 'Power bill',
      category: ExpenseCategory.bills,
      amountPaise: 418000,
      payerName: 'Dad',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 2)),
    ),
    Expense(
      id: 'f-3',
      space: SpaceType.family,
      title: 'D-Mart monthly stock',
      category: ExpenseCategory.groceries,
      amountPaise: 845000,
      payerName: 'Mom',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 6)),
    ),
    Expense(
      id: 'f-4',
      space: SpaceType.family,
      title: 'Health checkup lab',
      category: ExpenseCategory.health,
      amountPaise: 320000,
      payerName: 'Dad',
      createdAtUtc: now.subtract(const Duration(days: 4)),
    ),
    Expense(
      id: 'f-5',
      space: SpaceType.family,
      title: 'Family dinner out',
      category: ExpenseCategory.food,
      amountPaise: 365000,
      payerName: 'You',
      createdAtUtc: now.subtract(const Duration(days: 7)),
    ),
    Expense(
      id: 'f-6',
      space: SpaceType.family,
      title: 'Indane LPG cylinder',
      category: ExpenseCategory.bills,
      amountPaise: 86000,
      payerName: 'Mom',
      createdAtUtc: now.subtract(const Duration(days: 10)),
    ),

    // Goa Trip
    Expense(
      id: 'g-1',
      space: SpaceType.trip,
      tripId: kDefaultTripId,
      title: 'Baga beach shack',
      category: ExpenseCategory.food,
      amountPaise: 245000,
      payerName: 'Rahul',
      payerMemberId: 'm-rahul',
      createdAtUtc: now.subtract(const Duration(hours: 3)),
      splitMode: SplitMode.equal,
      splits: splitEqualPaise(245000, goaIds),
    ),
    Expense(
      id: 'g-2',
      space: SpaceType.trip,
      tripId: kDefaultTripId,
      title: 'Anjuna villa stay',
      category: ExpenseCategory.travel,
      amountPaise: 1080000,
      payerName: 'You',
      payerMemberId: 'm-you',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 4)),
      source: ExpenseSource.smart,
      splitMode: SplitMode.equal,
      splits: splitEqualPaise(1080000, goaIds),
    ),
    Expense(
      id: 'g-3',
      space: SpaceType.trip,
      tripId: kDefaultTripId,
      title: 'Scooty rental (2 days)',
      category: ExpenseCategory.auto,
      amountPaise: 160000,
      payerName: 'Sneha',
      payerMemberId: 'm-sneha',
      createdAtUtc: now.subtract(const Duration(days: 1, hours: 9)),
      splitMode: SplitMode.equal,
      splits: splitEqualPaise(160000, goaIds),
    ),
    Expense(
      id: 'g-4',
      space: SpaceType.trip,
      tripId: kDefaultTripId,
      title: 'Sunset cruise tickets',
      category: ExpenseCategory.fun,
      amountPaise: 270000,
      payerName: 'You',
      payerMemberId: 'm-you',
      createdAtUtc: now.subtract(const Duration(days: 3)),
      splitMode: SplitMode.equal,
      splits: splitEqualPaise(270000, goaIds),
    ),
  ];
}
