import '../data/app_db.dart';
import 'card_library.dart';

class CollectionStats {
  final Set<String> labels; // different things found
  final int totalFinds; // including repeats
  final Map<String, int> byCategory; // different things per category
  final int rare; // different rare things
  final int totalClasses;

  const CollectionStats({
    required this.labels,
    required this.totalFinds,
    required this.byCategory,
    required this.rare,
    required this.totalClasses,
  });

  int get distinct => labels.length;
  int inCategory(String c) => byCategory[c] ?? 0;

  static CollectionStats from(List<FindRecord> finds, CardLibrary lib) {
    final labels = finds.map((f) => f.label).toSet();
    final byCat = <String, int>{};
    var rare = 0;
    for (final l in labels) {
      final c = lib.forLabel(l);
      byCat[c.category] = (byCat[c.category] ?? 0) + 1;
      if (c.rarity == 'rare') rare++;
    }
    return CollectionStats(
      labels: labels,
      totalFinds: finds.length,
      byCategory: byCat,
      rare: rare,
      totalClasses: lib.count,
    );
  }
}

class BadgeDef {
  final String id;
  final String emoji;
  final String name;
  final String description;
  final bool Function(CollectionStats) test;
  const BadgeDef(this.id, this.emoji, this.name, this.description, this.test);
}

class BadgeCatalog {
  static final List<BadgeDef> all = [
    BadgeDef('first', '🌟', 'First Find', 'Find your very first object!',
        (s) => s.distinct >= 1),
    BadgeDef('five', '🥉', 'Explorer', 'Find 5 different things.',
        (s) => s.distinct >= 5),
    BadgeDef('ten', '🥈', 'Super Explorer', 'Find 10 different things.',
        (s) => s.distinct >= 10),
    BadgeDef('twentyfive', '🥇', 'Master Explorer',
        'Find 25 different things.', (s) => s.distinct >= 25),
    BadgeDef('animals', '🦁', 'Animal Explorer', 'Find 5 different animals.',
        (s) => s.inCategory('Animals') >= 5),
    BadgeDef('food', '🍕', 'Foodie', 'Find 5 different foods.',
        (s) => s.inCategory('Food') >= 5),
    BadgeDef('home', '🏠', 'Home Hero', 'Find 5 different things at home.',
        (s) => s.inCategory('Home') >= 5),
    BadgeDef('toys', '🧸', 'Toy Collector', 'Find 3 toys or school things.',
        (s) => s.inCategory('Toys & School') >= 3),
    BadgeDef('nature', '🌳', 'Nature Lover', 'Find a flower and a tree.',
        (s) => s.inCategory('Nature') >= 2),
    BadgeDef('vehicles', '🚗', 'Vehicle Fan', 'Find 4 different vehicles.',
        (s) => s.inCategory('Vehicles') >= 4),
    BadgeDef('rare', '✨', 'Rare Hunter', 'Find 3 rare things.',
        (s) => s.rare >= 3),
    BadgeDef('champion', '👑', 'Poke Champion', 'Find everything in the book!',
        (s) => s.totalClasses > 0 && s.distinct >= s.totalClasses),
  ];

  static List<BadgeDef> newlyUnlocked(
          CollectionStats before, CollectionStats after) =>
      [
        for (final b in all)
          if (!b.test(before) && b.test(after)) b,
      ];
}