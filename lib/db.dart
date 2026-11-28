import 'package:hive_flutter/adapters.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/activity.model.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/src/features/Workout/models/fatigue.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/src/features/Journal/models/journalBook.model.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/core/models/key.model.dart';
import 'package:performance_tracker/core/models/log.model.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/services/maintainance.service.dart';
import 'package:performance_tracker/core/services/migration.service.dart';
import 'package:performance_tracker/src/features/Coach/models/AiResponse.model.dart';
import 'package:performance_tracker/src/features/Coach/models/report.model.dart';

enum Collections
{
  foods('foodCollection'),
  days('daysCollection'),
  users('usersCollection'),
  routines('routines'),
  workouts('workouts'),
  journey('journey'),
  advices('advices'),
  conversations('conversations'),
  reports('reports'),
  journal('journal'),
  key('key'),
  logs('logs'),
  fatigueEntries('fatigueEntries'),
  userGoals('userGoals');
  final String value;
  const Collections(this.value);
}

Future<void> setupHiveDb() async
{
  await Hive.initFlutter();

  Hive.registerAdapter(FoodAdapter());
  Hive.registerAdapter(MacroNutrientsAdapter());
  Hive.registerAdapter(MicroNutrientsAdapter());
  Hive.registerAdapter(MeasuredUnitAdapter());
  Hive.registerAdapter(DayAdapter());
  Hive.registerAdapter(MealAdapter());
  Hive.registerAdapter(MealCodeAdapter());
  Hive.registerAdapter(DayCommentsAdapter());
  Hive.registerAdapter(GeneratedCommentAdapter());
  Hive.registerAdapter(UserAdapter());
  Hive.registerAdapter(UserGoalsAdapter());
  Hive.registerAdapter(GenderAdapter());
  Hive.registerAdapter(ActivityLevelAdapter());
  Hive.registerAdapter(WorkoutAdapter());
  Hive.registerAdapter(RoutineAdapter());
  Hive.registerAdapter(WorkSetAdapter());
  Hive.registerAdapter(TrackEntryAdapter());
  Hive.registerAdapter(ActivityAdapter());
  Hive.registerAdapter(JourneyAdapter());
  Hive.registerAdapter(AdviceAdapter());
  Hive.registerAdapter(AdviceStatusAdapter());
  Hive.registerAdapter(WorkoutVolumeAdapter());
  Hive.registerAdapter(JourneyLogAdapter());
  Hive.registerAdapter(JourneyStatusAdapter());
  Hive.registerAdapter(AdviceSetAdapter());
  Hive.registerAdapter(AiResponseAdapter());
  Hive.registerAdapter(ChatRolesAdapter());
  Hive.registerAdapter(ChatPartAdapter());
  Hive.registerAdapter(AiChatSegmentAdapter());
  Hive.registerAdapter(AiChatContentAdapter());
  Hive.registerAdapter(ReportAdapter());
  Hive.registerAdapter(EntityTypeAdapter());
  Hive.registerAdapter(JournalBookAdapter());
  Hive.registerAdapter(JournalAdapter());
  Hive.registerAdapter(SecretAppKeyAdapter());
  Hive.registerAdapter(LogModelAdapter());
  Hive.registerAdapter(FatigueEntryAdapter());
  Hive.registerAdapter(UserGoalAdapter());


  await Hive.openBox<Food>(Collections.foods.value);
  await Hive.openBox<Day>(Collections.days.value);
  await Hive.openBox<User>(Collections.users.value);
  await Hive.openBox<Routine>(Collections.routines.value);
  await Hive.openBox<Workout>(Collections.workouts.value);
  await Hive.openBox<Journey>(Collections.journey.value);
  await Hive.openBox<AdviceSet>(Collections.advices.value);
  await Hive.openBox<AiChatContent>(Collections.conversations.value);
  await Hive.openBox<Report>(Collections.reports.value);
  await Hive.openBox<JournalBook>(Collections.journal.value);
  await Hive.openBox<SecretAppKey>(Collections.key.value);
  await Hive.openBox<LogModel>(Collections.logs.value);
  await Hive.openBox<FatigueEntry>(Collections.fatigueEntries.value);
  await Hive.openBox<UserGoal>(Collections.userGoals.value);
  await locator<MigrationService>().runStartupMigrations();
  var maintainance = locator<MaintainanceService>();
  await maintainance.cleanUp();
  // await Hive.deleteBoxFromDisk(Collections.foods.value);
  // await Hive.deleteBoxFromDisk(Collections.days.value);
  // await Hive.deleteBoxFromDisk(Collections.users.value);
  // await Hive.deleteBoxFromDisk(Collections.routines.value);
  // await Hive.deleteBoxFromDisk(Collections.workouts.value);
  // await Hive.deleteBoxFromDisk(Collections.journey.value);
  // await Hive.deleteBoxFromDisk(Collections.advices.value);
  // await Hive.deleteBoxFromDisk(Collections.conversations.value);
  // await Hive.deleteBoxFromDisk(Collections.reports.value);
  // await Hive.deleteBoxFromDisk(Collections.journal.value);

}

