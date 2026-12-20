import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class CardInfo {
  final String id;
  final String name;
  final String emoji;
  final String category;
  final String rarity;
  final List<String> facts;
  final bool safe;

  const CardInfo({
    required this.id,
    required this.name,
    required this.emoji,
    required this.category,
    required this.rarity,
    required this.facts,
    required this.safe,
  });

  factory CardInfo.fromJson(Map<String, dynamic> j) => CardInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        emoji: (j['emoji'] as String?) ?? '\u2753',
        category: (j['category'] as String?) ?? 'Other',
        rarity: (j['rarity'] as String?) ?? 'common',
        facts: ((j['facts'] as List?) ?? []).map((e) => e.toString()).toList(),
        safe: (j['safe'] as bool?) ?? true,
      );

  /// Plain card for a label that has no entry in cards.json
  factory CardInfo.fallback(String label) {
    final s = label.replaceAll('_', ' ');
    final name = s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    return CardInfo(
      id: label,
      name: name,
      emoji: '\u2753',
      category: 'Discovery',
      rarity: 'common',
      facts: const [],
      safe: true,
    );
  }

  String get rarityLabel =>
      rarity.isEmpty ? rarity : rarity[0].toUpperCase() + rarity.substring(1);
}

class CardLibrary {
  final Map<String, CardInfo> _cards;
  CardLibrary._(this._cards);

  static Future<CardLibrary> load() async {
    final text = await rootBundle.loadString('assets/data/cards.json');
    final list = jsonDecode(text) as List;
    final map = <String, CardInfo>{};
    for (final item in list) {
      final card = CardInfo.fromJson(item as Map<String, dynamic>);
      map[card.id] = card;
    }
    return CardLibrary._(map);
  }

  CardInfo forLabel(String label) => _cards[label] ?? CardInfo.fallback(label);

  /// Labels from the model that have no card (should be empty)
  List<String> missing(List<String> labels) =>
      labels.where((l) => !_cards.containsKey(l)).toList();

  int get count => _cards.values.where((c) => c.safe).length;

  /// All cards, sorted by category and name (for the collection book)
  List<CardInfo> get all {
    final list = _cards.values.where((c) => c.safe).toList();
    list.sort((a, b) {
      final c = a.category.compareTo(b.category);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return list;
  }
}