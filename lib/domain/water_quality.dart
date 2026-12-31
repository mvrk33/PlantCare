/// Which water suits a plant. Salt comes with the water and stays in the soil,
/// above all in a pot. No network and no files in here.
library;

/// How much dissolved salt a kind of plant takes, by its sources.
///
/// The limits are for the salt in the water, as TDS in mg/l. They follow the
/// guide of the FAO (Irrigation and Drainage Paper 29): below 450 is fine for
/// all, above 2000 only few grow well. See docs/PLANT_DATA.md.
enum SaltTolerance {
  sensitive(450),
  medium(1000),
  tolerant(2000);

  const SaltTolerance(this.limit);

  final int limit;
}

/// What some leaves do not like in tap water.
enum WaterTrouble { fluoride, chlorine, hard }

final class WaterNeeds {
  const WaterNeeds({
    this.salt,
    this.avoid = const {},
    this.isByRelative = false,
  });

  /// Null when no source tells.
  final SaltTolerance? salt;
  final Set<WaterTrouble> avoid;

  /// Whether the source is about plants of the same genus.
  final bool isByRelative;

  bool get isKnown => salt != null || avoid.isNotEmpty;
}

enum WaterKind { tap, bore, pure }

/// The water that the user has at home.
final class HomeWater {
  const HomeWater(this.kind, {this.tds});

  final WaterKind kind;

  /// In mg/l, if it was ever measured.
  final int? tds;

  static const mostTds = 20000;
}

enum WaterFit {
  /// Just use it.
  fine,

  /// Chlorine goes when the water stands open for a day.
  letStand,

  /// Nobody has written about it, and this water has much salt.
  unsure,

  /// Rain, RO or other purified water is better.
  purer,
}

/// Whether [water] suits a plant with [needs].
WaterFit fitOf(WaterNeeds needs, HomeWater water) {
  if (water.kind == WaterKind.pure) return WaterFit.fine;
  // Fluoride and lime stay in the water, however long it stands.
  if (needs.avoid.contains(WaterTrouble.fluoride) ||
      needs.avoid.contains(WaterTrouble.hard)) {
    return WaterFit.purer;
  }
  final salt =
      water.tds ??
      // Not measured: tap water mostly has little, bore water often much.
      (water.kind == WaterKind.tap ? 0 : SaltTolerance.medium.limit);
  final limit = needs.salt?.limit;
  if (limit == null) {
    if (salt > SaltTolerance.sensitive.limit) return WaterFit.unsure;
  } else if (salt > limit) {
    return WaterFit.purer;
  }
  return water.kind == WaterKind.tap &&
          needs.avoid.contains(WaterTrouble.chlorine)
      ? WaterFit.letStand
      : WaterFit.fine;
}
