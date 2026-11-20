// House rules + housemate compatibility.
//
// A landlord describes the house with the questions below (optional). A
// student answers the SAME questions about themselves (Profile > Housemate
// preferences). The match score compares the two answers.
//
// Answers are stored as {question key: option index} in a jsonb column
// (properties.lifestyle and profiles.lifestyle), see
// supabase/house_rules_compatibility.sql.
import 'package:flutter/material.dart';

class LifestyleQ {
  final String key, title;
  final IconData icon;

  /// How the landlord words each option (describes the house).
  final List<String> house;

  /// How the student words each option (describes themselves).
  final List<String> me;

  /// true: options are in a line (quiet .. lively), so "next to" counts as a
  /// half match. false: options are separate choices (match or no match).
  final bool ordered;
  const LifestyleQ(
    this.key,
    this.title,
    this.icon,
    this.house,
    this.me, {
    this.ordered = false,
  });
}

const kLifestyleQs = <LifestyleQ>[
  LifestyleQ(
    'smoking',
    'Smoking',
    Icons.smoking_rooms_outlined,
    ['No smoking', 'Smoking allowed'],
    ["I don't smoke", 'I smoke'],
  ),
  LifestyleQ(
    'pets',
    'Pets',
    Icons.pets_outlined,
    ['No pets', 'Pets allowed'],
    ['No pets for me', 'I have or want pets'],
  ),
  LifestyleQ(
    'noise',
    'Noise level',
    Icons.volume_down_outlined,
    ['Quiet house', 'Moderate', 'Lively house'],
    ['I like it quiet', 'Moderate is fine', 'I like it lively'],
    ordered: true,
  ),
  LifestyleQ(
    'schedule',
    'Sleep schedule',
    Icons.bedtime_outlined,
    ['Early sleepers', 'Mixed schedules', 'Night owls'],
    ['Early bird', 'Flexible', 'Night owl'],
    ordered: true,
  ),
  LifestyleQ(
    'cleanliness',
    'Cleanliness',
    Icons.cleaning_services_outlined,
    ['Very tidy', 'Relaxed'],
    ['I keep things tidy', "I'm relaxed about it"],
  ),
  LifestyleQ(
    'guests',
    'Guests',
    Icons.groups_2_outlined,
    ['No guests', 'Occasional guests', 'Guests welcome'],
    ['I rarely have guests', 'Sometimes', 'I often have guests'],
    ordered: true,
  ),
  LifestyleQ(
    'gender',
    'Housemates',
    Icons.wc_outlined,
    ['Mixed', 'Male only', 'Female only'],
    ['Mixed is fine', 'Male only', 'Female only'],
  ),
];

/// Reads {key: index} out of a jsonb value, ignoring anything invalid.
Map<String, int> parseLifestyle(dynamic v) {
  final out = <String, int>{};
  if (v is Map) {
    for (final q in kLifestyleQs) {
      final x = v[q.key];
      if (x is num && x >= 0 && x < q.house.length) out[q.key] = x.toInt();
    }
  }
  return out;
}

class MatchRow {
  final LifestyleQ q;
  final int houseIdx, myIdx;
  final double score; // 0, 0.5 or 1
  const MatchRow(this.q, this.houseIdx, this.myIdx, this.score);
}

class MatchResult {
  final List<MatchRow> rows;
  const MatchResult(this.rows);

  /// Needs 3 questions answered on BOTH sides, otherwise a percentage would
  /// mean very little.
  bool get enough => rows.length >= 3;

  int get percent => rows.isEmpty
      ? 0
      : (rows.fold(0.0, (t, r) => t + r.score) / rows.length * 100).round();
}

double _score(LifestyleQ q, int house, int me) {
  if (house == me) return 1;
  if (q.key == 'gender') {
    // Mixed vs a single-gender house is a half match; male vs female is not.
    return (house == 0 || me == 0) ? 0.5 : 0;
  }
  if (q.key == 'pets' && house == 1 && me == 0) return 0.7; // fine for them
  if (q.ordered) return (house - me).abs() == 1 ? 0.5 : 0;
  return 0;
}

MatchResult compareLifestyle(Map<String, int> house, Map<String, int> me) {
  final rows = <MatchRow>[];
  for (final q in kLifestyleQs) {
    final h = house[q.key], m = me[q.key];
    if (h == null || m == null) continue;
    rows.add(MatchRow(q, h, m, _score(q, h, m)));
  }
  return MatchResult(rows);
}
