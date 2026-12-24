abstract final class Money {
  /// All money values in Endna are stored as integer piasters.
  static String format(int piasters) {
    final pounds = piasters ~/ 100;
    final remainder = piasters.abs() % 100;
    if (remainder == 0) return '$pounds ج';
    return '$pounds.${remainder.toString().padLeft(2, '0')} ج';
  }

  static int commission({
    required int foodSubtotalPiasters,
    required int rateBps,
  }) {
    return (foodSubtotalPiasters * rateBps / 10000).round();
  }
}
