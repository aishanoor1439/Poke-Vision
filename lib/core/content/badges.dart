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

  /// How many of these things have been found
  int countOf(List<String> ids) => ids.where(labels.contains).length;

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
    BadgeDef('first', '🌟', 'First Find', 'Find your very first thing!',
        (s) => s.distinct >= 1),
    BadgeDef('five', '🥉', 'Little Explorer', 'Find 5 different things.',
        (s) => s.distinct >= 5),
    BadgeDef('ten', '🥈', 'Super Explorer', 'Find 10 different things.',
        (s) => s.distinct >= 10),
    BadgeDef('twentyfive', '🥇', 'Master Explorer',
        'Find 25 different things.', (s) => s.distinct >= 25),
    BadgeDef('fifty', '🏆', 'Treasure Hunter', 'Find 50 different things.',
        (s) => s.distinct >= 50),
    BadgeDef('champion', '👑', 'Super Champion', 'Find everything in the book!',
        (s) => s.totalClasses > 0 && s.distinct >= s.totalClasses),
    BadgeDef('animals', '🦁', 'Animal Friend', 'Find 5 different animals.',
        (s) => s.inCategory('Animals') >= 5),
    BadgeDef('pets', '🐶', 'Pet Pal', 'Find 3 pets: cat, dog, rabbit, fish or bird.',
        (s) => s.countOf(['cat', 'dog', 'rabbit', 'goldfish', 'bird']) >= 3),
    BadgeDef('bugs', '🐞', 'Bug Buddy', 'Find 3 tiny creatures: bee, butterfly, ladybug or snail.',
        (s) => s.countOf(['bee', 'butterfly', 'ladybug', 'snail']) >= 3),
    BadgeDef('farm', '🐄', 'Farm Friend', 'Find 3 farm animals.',
        (s) => s.countOf(['cattle', 'sheep', 'pig', 'chicken', 'horse', 'duck']) >= 3),
    BadgeDef('food', '🍕', 'Yummy Hunter', 'Find 5 different foods.',
        (s) => s.inCategory('Food') >= 5),
    BadgeDef('fruit', '🍎', 'Fruit Lover', 'Find 4 different fruits.',
        (s) => s.countOf(['apple', 'banana', 'orange', 'strawberry', 'watermelon', 'lemon', 'pear', 'pineapple']) >= 4),
    BadgeDef('chef', '🍴', 'Little Chef', 'Find 4 things from the kitchen table.',
        (s) => s.countOf(['bowl', 'plate', 'fork', 'spoon', 'mug', 'bottle']) >= 4),
    BadgeDef('home', '🏠', 'Home Hero', 'Find 8 different things at home.',
        (s) => s.inCategory('Home') >= 8),
    BadgeDef('sleepy', '😴', 'Sleepy Head', 'Find 2 things for sleeping.',
        (s) => s.countOf(['bed', 'pillow', 'couch']) >= 2),
    BadgeDef('school', '🎒', 'School Star', 'Find 4 school things.',
        (s) => s.countOf(['backpack', 'book', 'pen', 'pencil_case', 'calculator', 'whiteboard', 'desk']) >= 4),
    BadgeDef('tech', '💻', 'Tech Whiz', 'Find 4 gadgets.',
        (s) => s.countOf(['laptop', 'computer_monitor', 'computer_keyboard', 'computer_mouse', 'mobile_phone', 'telephone', 'television', 'printer', 'headphones']) >= 4),
    BadgeDef('toys', '🧸', 'Toy Fan', 'Find 3 toys.',
        (s) => s.countOf(['toy', 'teddy_bear', 'doll', 'ball', 'balloon', 'kite', 'skateboard']) >= 3),
    BadgeDef('music', '🎸', 'Music Maker', 'Find a guitar and a piano.',
        (s) => s.countOf(['guitar', 'piano']) >= 2),
    BadgeDef('nature', '🌳', 'Nature Lover', 'Find a flower and a tree.',
        (s) => s.inCategory('Nature') >= 2),
    BadgeDef('vehicles', '🚗', 'Zoom Zoom', 'Find 4 different vehicles.',
        (s) => s.inCategory('Vehicles') >= 4),
    BadgeDef('rare', '✨', 'Special Finder', 'Find 3 very special things.',
        (s) => s.rare >= 3),
  ];

  static List<BadgeDef> newlyUnlocked(
          CollectionStats before, CollectionStats after) =>
      [
        for (final b in all)
          if (!b.test(before) && b.test(after)) b,
      ];
}