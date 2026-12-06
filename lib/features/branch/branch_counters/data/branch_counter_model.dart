/// Branch ka ek counter — apna manager aur apna cash counter.
class BranchCounter {
  final String id;
  final String branchId;
  final String name;
  final String? managerId;
  final String? managerName;

  const BranchCounter({
    required this.id,
    required this.branchId,
    required this.name,
    this.managerId,
    this.managerName,
  });

  factory BranchCounter.fromJson(Map<String, dynamic> json) => BranchCounter(
        id: json['id'].toString(),
        branchId: json['branch_id'].toString(),
        name: json['name']?.toString() ?? '',
        managerId: json['manager_id']?.toString(),
        managerName: (json['users'] as Map<String, dynamic>?)?['username']
            ?.toString(),
      );

  /// "Counter 1 · Ubaid" — dropdowns mein dikhane ke liye.
  String get label =>
      (managerName ?? '').isEmpty ? name : '$name · $managerName';
}

/// Counter assign karne ke liye branch ka manager.
class CounterManagerOption {
  final String id;
  final String name;
  const CounterManagerOption(this.id, this.name);
}
