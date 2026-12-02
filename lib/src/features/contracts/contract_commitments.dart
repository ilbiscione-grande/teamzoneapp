/// Kontrakt → Ekonomi (product owner, 2026-12-02): what the signed contracts
/// commit the club to, month by month for a calendar year. Read only; the
/// counting rules are in 20270508090000_contract_commitments.sql.
library;

class ContractMonth {
  const ContractMonth({
    required this.month,
    required this.total,
    this.player = 0,
    this.leader = 0,
    this.other = 0,
  });
  factory ContractMonth.fromJson(Map<String, dynamic> json) => ContractMonth(
    month: (json['month'] as num).toInt(),
    total: (json['total'] as num?)?.toInt() ?? 0,
    player: (json['player'] as num?)?.toInt() ?? 0,
    leader: (json['leader'] as num?)?.toInt() ?? 0,
    other: (json['other'] as num?)?.toInt() ?? 0,
  );

  /// 1–12.
  final int month;

  /// Whole kronor.
  final int total, player, leader, other;
}

/// Contracts paid per match, which cannot be summed: [count] contracts at
/// [kr] per match.
typedef ContractPerMatch = ({int kr, int count});

class ContractCommitments {
  const ContractCommitments({
    required this.year,
    this.months = const [],
    this.total = 0,
    this.player = 0,
    this.leader = 0,
    this.other = 0,
    this.contracts = 0,
    this.perMatch = const [],
  });
  factory ContractCommitments.fromJson(Map<String, dynamic> json) {
    final kinds = json['by_kind'] as Map<String, dynamic>? ?? const {};
    int kr(Object? value) => (value as num?)?.toInt() ?? 0;
    return ContractCommitments(
      year: (json['year'] as num).toInt(),
      months: [
        for (final item in json['months'] as List? ?? const [])
          ContractMonth.fromJson(item as Map<String, dynamic>),
      ],
      total: kr(json['total']),
      player: kr(kinds['player']),
      leader: kr(kinds['leader']),
      other: kr(kinds['other']),
      contracts: kr(json['contracts']),
      perMatch: [
        for (final item in json['per_match'] as List? ?? const [])
          (
            kr: kr((item as Map<String, dynamic>)['kr']),
            count: kr(item['count']),
          ),
      ],
    );
  }
  final int year, total, player, leader, other;

  /// Signed or terminated contracts with compensation in the year.
  final int contracts;
  final List<ContractMonth> months;
  final List<ContractPerMatch> perMatch;
}
