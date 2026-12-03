import '../ml/classifier.dart';
import 'card_library.dart';

/// The safe decision about what to show the child.
class Discovery {
  final bool mystery;
  final List<Prediction> guesses; // raw top-3 (debug line)
  final List<CardInfo> options; // cards to show, best first (empty if mystery)

  const Discovery({
    required this.mystery,
    required this.guesses,
    required this.options,
  });
}

class DiscoverySafety {
  /// Labels that mean "this is not one of our objects" (used by model v2)
  static const Set<String> unknownLabels = {'other'};

  /// Second and third guesses below this confidence are not offered to the child
  static const double minAlternative = 0.05;

  static Discovery decide(List<Prediction> preds, CardLibrary lib) {
    final top = preds.first;
    final mystery = unknownLabels.contains(top.label) ||
        top.confidence < Classifier.mysteryThreshold;

    final options = <CardInfo>[];
    if (!mystery) {
      for (final p in preds) {
        if (unknownLabels.contains(p.label)) continue;
        if (!identical(p, top) && p.confidence < minAlternative) continue;
        options.add(lib.forLabel(p.label));
      }
    }
    return Discovery(mystery: mystery, guesses: preds, options: options);
  }
}