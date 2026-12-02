/// Fatigue accumulated on one calendar day. Calculated from the logged sets,
/// never stored.
class DailyFatigue {
  final DateTime date;

  /// Muscle name -> fatigue accumulated that day.
  final Map<String, double> muscleFatigue;

  const DailyFatigue({required this.date, required this.muscleFatigue});
}
