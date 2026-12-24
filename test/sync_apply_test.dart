import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/repositories/day.repository.dart';
import 'package:performance_tracker/core/repositories/userGoal.repository.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Nutrition/repositories/food.repository.dart';
import 'package:performance_tracker/src/features/Workout/repositories/routine.repository.dart';

/// The rules the sync applies on the device: local changes win over
/// sync-down, server IDs are stored without marking records changed, synced
/// deletes are purged, and on the first sync into an existing account the
/// server's active goal wins.
void main() {
  late Directory dir;

  setUpAll(() {
    if (!locator.isRegistered<ApiClient>()) {
      locator.registerLazySingleton<ApiClient>(() => ApiClient());
    }
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sync_test');
    Hive.init(dir.path);
    await openSyncBoxes();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Map<String, dynamic> foodRecord(String clientId, int id, String name) => {
    'clientId': clientId,
    'id': id,
    'isDefault': false,
    'name': name,
    'imageUrl': null,
    'active': true,
    'servings': [
      {'servingsName': 'grams', 'inGrams': 1.0},
    ],
    'macros': [
      {'nutrient': 'protein', 'unit': 'g', 'value': 10.0},
    ],
    'micros': [],
  };

  test('local keys start at 1 and records made on the device are pending', () async {
    final box = SyncBox(SyncCollection.foods);
    final key = await box.add(foodRecord('a', 0, 'Oats'));
    expect(key, 1);
    expect(box.changedAfter(DateTime.now().toUtc().subtract(const Duration(minutes: 1))).length, 1);
    expect(box.changedAfter(DateTime.now().toUtc().add(const Duration(minutes: 1))), isEmpty);
  });

  test('sync-down keeps a food changed on the device, updates the others', () async {
    final repo = FoodRepository();
    final lastSync = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
    // Changed on the device after the last sync: local wins.
    final changedKey = await repo.store.add(foodRecord('changed', 1, 'Local name'));
    // Unchanged since the last sync: the server's version is applied.
    final syncedKey = await repo.store.add(foodRecord('synced', 2, 'Old name'));
    final synced = repo.store.get(syncedKey)!..['_updatedAt'] = lastSync.subtract(const Duration(days: 1)).toIso8601String();
    await repo.store.put(syncedKey, synced, touch: false);

    await repo.applyDown([
      foodRecord('changed', 1, 'Server name'),
      foodRecord('synced', 2, 'New name'),
      foodRecord('new', 3, 'From another phone'),
    ], lastSync);

    expect(repo.store.get(changedKey)!['name'], 'Local name');
    expect(repo.store.get(syncedKey)!['name'], 'New name');
    final newKey = repo.store.keyOf(clientId: 'new');
    expect(newKey, isNotNull);
    // A record that came from the server isn't uploaded again.
    expect(repo.pendingRecords(lastSync).map((r) => r['clientId']), ['changed']);
  });

  test('server IDs are stored without marking records changed', () async {
    final repo = FoodRepository();
    final key = await repo.store.add(foodRecord('a', 0, 'Oats'));
    final afterAdd = DateTime.now().toUtc().add(const Duration(seconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await repo.applyIds([
      {'clientId': 'a', 'id': 42},
    ]);
    expect(repo.store.get(key)!['id'], 42);
    expect(repo.pendingRecords(afterAdd), isEmpty);
  });

  test('a matching server ID finds a record that has no client ID match', () async {
    final box = SyncBox(SyncCollection.foods);
    final key = await box.add(foodRecord('local', 7, 'Oats'));
    expect(box.keyOf(clientId: 'unknown', id: 7), key);
    expect(box.keyOfRef({'clientId': 'local', 'id': 0}), key);
    expect(box.refTo(key), {'clientId': 'local', 'id': 7});
  });

  test('purging drops synced deletes and keeps pending ones', () async {
    final repo = RoutineRepository();
    final workout = await repo.workouts.add({'isDefault': false, 'name': 'Squat', 'active': true, 'volumes': []});
    final synced = await repo.sets.add({'_workoutKey': workout, 'value': 50.0, 'isActive': true, 'deleted': true, 'logs': []});
    final syncStart = DateTime.now().toUtc().add(const Duration(seconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final pending = await repo.sets.add({'_workoutKey': workout, 'value': 60.0, 'isActive': true, 'deleted': true, 'logs': []});

    await repo.purgeDeleted(syncStart);

    expect(repo.sets.get(synced), isNull);
    expect(repo.sets.get(pending), isNotNull);
  });

  test('logged foods upload with a reference to their food and come back to the same food', () async {
    final foods = FoodRepository();
    final days = DayRepository();
    final foodKey = await foods.store.add(foodRecord('food-a', 5, 'Rice'));
    final gramsServing = FoodRepository.servingLocalId(foodKey, 0);
    final date = DateTime(2026, 12, 24);
    await days.addLoggedFood(date, MealCode.lunch, gramsServing, 150);

    final up = days.pendingRecords(null).single;
    expect(up['date'], '2026-12-24');
    expect((up['meals'] as List).length, 5);
    final lunch = (up['meals'] as List).firstWhere((m) => m['mealCode'] == 'Lunch');
    final logged = (lunch['loggedFoods'] as List).single;
    expect(logged['food'], {'clientId': 'food-a', 'id': 5});
    expect(logged['servingName'], 'grams');
    expect(logged['quantity'], 150);

    // The same day coming back from the server (not changed locally since).
    final later = DateTime.now().toUtc().add(const Duration(minutes: 1));
    await days.applyDown([
      {'id': 9, 'date': '2026-12-24', 'meals': up['meals']},
    ], later);
    final day = await days.getDay(date);
    final food = day.meals.firstWhere((m) => m.mealCode == MealCode.lunch).foods.single;
    expect(food.id, foodKey);
    expect(food.quantity.value, 150);
    expect(food.macros.protein, closeTo(15, 0.001));
  });

  test('first sync into an existing account: the server active goal wins, unsynced goals go', () async {
    final repo = UserGoalRepository();
    // Made by onboarding on this device, never synced.
    await repo.addGoal(stepGoal: 8000, targetWeight: 70, caloricChangeGoal: 300);

    await repo.applyDown(
      records: [
        {'clientId': 'server-goal', 'id': 11, 'calorieChangeGoal': 500.0, 'stepGoal': 10000, 'targetWeight': 65.0, 'createdAt': '2026-01-01T00:00:00Z'},
      ],
      activeGoal: {'clientId': 'server-goal', 'id': 11},
      since: null,
    );

    final active = await repo.getActiveGoal();
    expect(active!.stepGoal, 10000);
    expect((await repo.getAllGoals()).length, 1);
    expect(repo.pendingActiveGoal(DateTime.now().toUtc().subtract(const Duration(minutes: 1))), isNull);
  });

  test('a later sync keeps the active goal switched on the device', () async {
    final repo = UserGoalRepository();
    final lastSync = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
    final local = await repo.addGoal(stepGoal: 8000, targetWeight: 70, caloricChangeGoal: 300);

    await repo.applyDown(
      records: [
        {'clientId': 'server-goal', 'id': 11, 'calorieChangeGoal': 500.0, 'stepGoal': 10000, 'targetWeight': 65.0, 'createdAt': '2026-01-01T00:00:00Z'},
      ],
      activeGoal: {'clientId': 'server-goal', 'id': 11},
      since: lastSync,
    );

    expect((await repo.getActiveGoal())!.id, local.id);
    expect((await repo.getAllGoals()).length, 2);
  });
}
