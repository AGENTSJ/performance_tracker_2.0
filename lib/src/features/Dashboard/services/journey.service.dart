import 'package:flutter/material.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/src/features/Dashboard/repositories/journey.repository.dart';
import 'package:performance_tracker/src/features/Dashboard/services/health.service.dart';

class JourneyBadge {
  String title;
  Image badgeImage;
  JourneyBadge({required this.title, required this.badgeImage});
}

/// Journeys, kept on the device (synced with the backend). Their progress is
/// computed on the device from the logged days and steps.
class JourneyService {
  final _journeyRepo = locator<JourneyRepository>();
  final _healthService = locator<HealthService>();
  final beginnerBadge = JourneyBadge(title: "Beginner", badgeImage: Image.asset("assets/1Badge.png",));
  final proBadge = JourneyBadge(title: "Pro", badgeImage: Image.asset("assets/2Badge.png",));
  final advancedBadge = JourneyBadge(title: "Advanced", badgeImage: Image.asset("assets/3Badge.png",));
  final conquerBadge = JourneyBadge(title: "Conquer", badgeImage: Image.asset("assets/4Badge.png",));

  /// Fires with the ongoing journey whenever it is loaded or changes.
  final ValueNotifier<Journey?> activeJourneyNotifier = ValueNotifier(null);

  /// The ongoing journey, or null.
  Future<Journey?> getActiveJourney() async {
    final journey = await _journeyRepo.getActiveJourney();
    activeJourneyNotifier.value = journey;
    return journey;
  }

  /// Syncs recent steps from the device and returns the ongoing journey with
  /// fresh progress, or null when no journey is ongoing.
  Future<Journey?> refreshActiveJourney() async {
    await _healthService.syncRecentSteps();
    return getActiveJourney();
  }

  /// The goal [journey] is measured against.
  UserGoal getJourneyGoal(Journey journey) => journey.goal;

  /// Starts a journey today against the active goal.
  Future<Journey> startJourney({DateTime? startDate}) async {
    final journey = await _journeyRepo.startJourney(startDate ?? DateTime.now());
    activeJourneyNotifier.value = journey;
    return journey;
  }

  /// Ends [journey] today as failed, with the user's [reason].
  Future<Journey> stopJourney(Journey journey, String reason) async {
    final ended = await _journeyRepo.stopJourney(journey.id, DateTime.now(), reason);
    activeJourneyNotifier.value = null;
    return ended;
  }

  /// Ends [journey] today as completed.
  Future<Journey> completeJourney(Journey journey) async {
    final ended = await _journeyRepo.completeJourney(journey.id, DateTime.now());
    activeJourneyNotifier.value = null;
    return ended;
  }

  /// Removes an ended journey.
  Future<void> deleteJourney(Journey journey) async {
    await _journeyRepo.deleteJourney(journey.id);
  }

  JourneyBadge? getBadge(double percentageCompleted)
  {
    if(percentageCompleted>=0 && percentageCompleted<25)
    {
      return beginnerBadge;
    }
    if(percentageCompleted>=25 && percentageCompleted<50)
    {
      return proBadge;
    }
    if(percentageCompleted>=50 && percentageCompleted<75)
    {
      return advancedBadge;
    }
    if(percentageCompleted>=75 && percentageCompleted<100)
    {
      return conquerBadge;
    }
    return null;
  }

  /// All journeys, most recently started first.
  Future<List<Journey>> getAllJourney() => _journeyRepo.getAllJourneys();

  /// Forgets the cached journey (on sign-out).
  void invalidate() {
    activeJourneyNotifier.value = null;
  }
}
