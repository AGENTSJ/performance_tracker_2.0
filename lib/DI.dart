import 'package:get_it/get_it.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/auth/auth.service.dart';
import 'package:performance_tracker/core/repositories/activity.repository.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/core/sync/sync_prefs.dart';
import 'package:performance_tracker/core/sync/sync.service.dart';
import 'package:performance_tracker/src/features/Workout/repositories/advice.repository.dart';
import 'package:performance_tracker/src/features/Coach/repositories/conversation.respository.dart';
import 'package:performance_tracker/core/services/dataAdaptation.service.dart';
import 'package:performance_tracker/core/repositories/day.repository.dart';
import 'package:performance_tracker/core/repositories/userGoal.repository.dart';
import 'package:performance_tracker/src/features/Nutrition/repositories/food.repository.dart';
import 'package:performance_tracker/src/features/Journal/repositories/journal.repository.dart';
import 'package:performance_tracker/src/features/Dashboard/repositories/journey.repository.dart';
import 'package:performance_tracker/core/repositories/key.repository.dart';
import 'package:performance_tracker/core/repositories/log.repository.dart';
import 'package:performance_tracker/src/features/Coach/repositories/report.repository.dart';
import 'package:performance_tracker/src/features/Workout/repositories/routine.repository.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/core/services/avatar.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/comments.service.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/services/config.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/features/Workout/services/fatigue.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/foods.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/health.service.dart';
import 'package:performance_tracker/src/features/Journal/services/journal.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/core/services/key.service.dart';
import 'package:performance_tracker/core/services/log.service.dart';
import 'package:performance_tracker/src/features/Coach/services/report.service.dart';
import 'package:performance_tracker/core/services/rest.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/nutritionInfoProvide.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Coach/services/trainer.agent.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/src/features/Coach/usecases/coach_client_mcp.dart';
import 'package:performance_tracker/src/features/Coach/usecases/coach_server.mcp.dart';

final GetIt locator = GetIt.instance;

setUpDependencyInjection()
{
  // API and auth (Google login through Auth0).
  locator.registerLazySingleton<ApiClient>(()=>ApiClient());
  locator.registerLazySingleton<AuthService>(()=>AuthService());
  locator.registerLazySingleton<AccountService>(()=>AccountService());
  locator.registerLazySingleton<SyncPrefs>(()=>SyncPrefs());
  locator.registerLazySingleton<SyncService>(()=>SyncService());

  locator.registerLazySingleton<FoodService>(()=>FoodService());
  locator.registerLazySingleton<RestService>(()=>RestService());
  locator.registerLazySingleton<AiService>(()=>AiService());
  locator.registerLazySingleton<DayService>(()=>DayService());
  locator.registerLazySingleton<CommonService>(()=>CommonService());
  locator.registerLazySingleton<NutritionServiceProvider>(()=>NutritionServiceProvider());
  locator.registerLazySingleton<CommentsService>(()=>CommentsService());
  locator.registerLazySingleton<AvatarService>(()=>AvatarService());
  locator.registerLazySingleton<UserGoalsService>(()=>UserGoalsService());
  locator.registerLazySingleton<UserService>(()=>UserService());
  locator.registerLazySingleton<WorkoutService>(()=>WorkoutService());
  locator.registerLazySingleton<FatigueService>(()=>FatigueService());
  locator.registerLazySingleton<RoutineService>(()=>RoutineService());
  locator.registerLazySingleton<DataService>(()=>DataService());
  locator.registerLazySingleton<HealthService>(()=>HealthService());
  locator.registerLazySingleton<TrainerAgentService>(()=>TrainerAgentService());
  locator.registerLazySingleton<JourneyService>(()=>JourneyService());
  locator.registerLazySingleton<AdviceService>(()=>AdviceService());
  locator.registerLazySingleton<ReportService>(()=>ReportService());
  locator.registerLazySingleton<JournalService>(()=>JournalService());
  locator.registerLazySingleton<CoachClientMcp>(()=>CoachClientMcp());
  locator.registerLazySingleton<CoachServerMcp>(()=>CoachServerMcp());
  locator.registerLazySingleton<LogService>(()=>LogService());
  locator.registerLazySingleton<KeyService>(()=>KeyService());
  locator.registerLazySingleton<ConfigService>(()=>ConfigService());

  // Repo
  locator.registerLazySingleton<AdviceRepository>(()=>AdviceRepository());
  locator.registerLazySingleton<ReportRepository>(()=>ReportRepository());
  locator.registerLazySingleton<FoodRepository>(()=>FoodRepository());
  locator.registerLazySingleton<DayRepository>(()=>DayRepository());
  locator.registerLazySingleton<DayCommentsRepository>(()=>DayCommentsRepository());
  locator.registerLazySingleton<ActivityRepository>(()=>ActivityRepository());
  locator.registerLazySingleton<UserGoalRepository>(()=>UserGoalRepository());
  locator.registerLazySingleton<UserRepository>(()=>UserRepository());
  locator.registerLazySingleton<RoutineRepository>(()=>RoutineRepository());
  locator.registerLazySingleton<JourneyRepository>(()=>JourneyRepository());
  locator.registerLazySingleton<ConversationRepository>(()=>ConversationRepository());
  locator.registerLazySingleton<JournalRepository>(()=>JournalRepository());
  locator.registerLazySingleton<KeyRepository>(()=>KeyRepository());
  locator.registerLazySingleton<LogRepository>(()=>LogRepository());
}