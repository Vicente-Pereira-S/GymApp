String formatWeight(double weightKg) {
  if (weightKg == weightKg.roundToDouble()) {
    return weightKg.toStringAsFixed(0);
  }

  return weightKg.toString();
}
