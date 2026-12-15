/// Shared value types for the valuation form.
enum TriState { unknown, yes, no }

enum PropertyKind { apartment, villa, presell }

extension PropertyKindSlug on PropertyKind {
  String get slug => switch (this) {
    PropertyKind.apartment => 'apartment-sell',
    PropertyKind.villa => 'house-villa-sell',
    PropertyKind.presell => 'presell',
  };
}
