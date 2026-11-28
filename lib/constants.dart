const MAX_FOOD_QUANTITY_LIMIT = 1000.0;
const double minimumHumanHeightInCm = 50;
const double maximumHumanHeightInCm = 275.0; 

const double minimumHumanWeightInKg = 20.0; // Minimum plausible human weight in kg
const double maximumHumanWeightInKg = 635.0; // Maximum recorded human weight in kg
final double CALORIE_DEFICIT_LIMIT = 500;
final double CAL_SURPLUS_LIMIT = 300;
final int STANDARD_STEP_LIMIT = 5000;
final double CALORIES_IN_1KG_FAT = 7700;

// Maintenance journey tuning
// Treat the user as "maintaining" when their target weight is within this many
// kg of their current weight (or when they have no caloric change goal).
final double MAINTENANCE_WEIGHT_TOLERANCE_KG = 0.5;
// A day counts as "on track" while maintaining if its calories are within this
// percentage (+/-) of that day's maintenance calories.
final double MAINTENANCE_ADHERENCE_TOLERANCE_PERCENT = 10;
// Length of a maintenance journey, measured in adherent days.
final int MAINTENANCE_JOURNEY_DAYS = 30;

final double PERCENTAGE_DROP_PER_SET = 15;

final double RECOMMENDED_B_M_I = 21.0;
/// A muscle a workout trains. [code] is the backend value; [displayName] is
/// what the app shows and stores in WorkoutVolume.muscleName.
enum Muscle {
  chest('chest', 'Chest'),
  back('back', 'Back'),
  frontDeltoid('frontDeltoid', 'Front Deltoid'),
  medialDeltoid('medialDeltoid', 'Medial Deltoid'),
  rearDeltoid('rearDeltoid', 'Rear Deltoid'),
  biceps('biceps', 'Biceps'),
  triceps('triceps', 'Triceps'),
  forearms('forearms', 'Forearms'),
  abdominals('abdominals', 'Abdominals'),
  obliques('obliques', 'Obliques'),
  glutes('glutes', 'Glutes'),
  quadriceps('quadriceps', 'Quadriceps'),
  hamstrings('hamstrings', 'Hamstrings'),
  calves('calves', 'Calves'),
  traps('traps', 'Traps'),
  lats('lats', 'Lats'),
  neck('neck', 'Neck'),
  lowerBack('lowerBack', 'Lower Back'),
  hipFlexors('hipFlexors', 'Hip Flexors'),
  adductors('adductors', 'Adductors'),
  abductors('abductors', 'Abductors');

  final String code;
  final String displayName;
  const Muscle(this.code, this.displayName);

  static Muscle? fromCode(String code) =>
      Muscle.values.where((m) => m.code == code).firstOrNull;

  /// Accepts a display name or a code, ignoring case and spaces. The old
  /// single "Shoulders" muscle maps to the front deltoid.
  static Muscle? fromName(String name) {
    final key = name.replaceAll(' ', '').toLowerCase();
    if (key == 'shoulders' || key == 'shoulder') return Muscle.frontDeltoid;
    return Muscle.values
        .where((m) => m.code.toLowerCase() == key)
        .firstOrNull;
  }
}

/// Display names of every muscle, in [Muscle] order.
final List<String> TRAINABLE_MUSCLES =
    Muscle.values.map((m) => m.displayName).toList();
