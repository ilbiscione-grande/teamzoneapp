/// Reseersättning step 3 (product owner, 2026-12-01): expenses with a receipt
/// (parking, tickets, tolls, material) in the same journal as the trips and
/// sent in the same claim. Plan: docs/implementation/travel-reimbursement.md.
library;

import 'package:flutter/material.dart';

const travelExpenseKinds = [
  'parking',
  'transit',
  'toll',
  'material',
  'food',
  'other',
];

String travelExpenseKind(String kind, bool swedish) => switch (kind) {
  'parking' => swedish ? 'Parkering' : 'Parking',
  'transit' => swedish ? 'Tåg, buss, taxi' : 'Train, bus, taxi',
  'toll' => swedish ? 'Bro, trängselskatt' : 'Toll',
  'material' => swedish ? 'Material' : 'Material',
  'food' => swedish ? 'Mat' : 'Food',
  _ => swedish ? 'Annat' : 'Other',
};

IconData travelExpenseIcon(String kind) => switch (kind) {
  'parking' => Icons.local_parking,
  'transit' => Icons.train_outlined,
  'toll' => Icons.toll_outlined,
  'material' => Icons.shopping_bag_outlined,
  'food' => Icons.restaurant_outlined,
  _ => Icons.receipt_long_outlined,
};

/// "45,50 kr", "1 234 kr".
String formatTravelKronor(double amount) {
  final cents = (amount * 100).round();
  final whole = (cents ~/ 100).abs().toString();
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(whole[i]);
  }
  final rest = cents.abs() % 100;
  final sign = cents < 0 ? '-' : '';
  return rest == 0
      ? '$sign$grouped kr'
      : '$sign$grouped,${rest.toString().padLeft(2, '0')} kr';
}

/// "45,50", "45.5", "1 234" → kronor; null when it is not an amount.
double? parseTravelKronor(String text) {
  final clean = text.trim().replaceAll(RegExp(r'[\s ]'), '');
  if (!RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(clean)) return null;
  return double.parse(clean.replaceAll(',', '.'));
}

class TravelReceipt {
  const TravelReceipt({
    required this.id,
    required this.objectKey,
    required this.mimeType,
    this.sizeBytes = 0,
  });
  factory TravelReceipt.fromJson(Map<String, dynamic> json) => TravelReceipt(
    id: json['id'] as String,
    objectKey: json['object_key'] as String,
    mimeType: json['mime_type'] as String? ?? '',
    sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
  );
  final String id, objectKey, mimeType;
  final int sizeBytes;
}

class TravelExpense {
  const TravelExpense({
    required this.id,
    required this.spentOn,
    required this.kind,
    required this.description,
    required this.amount,
    required this.revision,
    this.note = '',
    this.claimId,
    this.receipt,
  });
  factory TravelExpense.fromJson(Map<String, dynamic> json) => TravelExpense(
    id: json['id'] as String,
    spentOn: DateTime.parse(json['spent_on'] as String),
    kind: json['kind'] as String? ?? 'other',
    description: json['description'] as String? ?? '',
    amount: (json['amount'] as num).toDouble(),
    revision: (json['revision'] as num).toInt(),
    note: json['note'] as String? ?? '',
    claimId: json['claim_id'] as String?,
    receipt: json['receipt'] is Map<String, dynamic>
        ? TravelReceipt.fromJson(json['receipt'] as Map<String, dynamic>)
        : null,
  );
  final String id, kind, description, note;
  final DateTime spentOn;
  final double amount;
  final int revision;
  final String? claimId;

  /// Needed before the expense can be sent.
  final TravelReceipt? receipt;
}

/// What is saved of an expense; the id is chosen here.
class TravelExpenseDraft {
  const TravelExpenseDraft({
    required this.id,
    required this.spentOn,
    required this.kind,
    required this.description,
    required this.amount,
    this.note = '',
  });
  final String id, kind, description, note;
  final DateTime spentOn;
  final double amount;
}
