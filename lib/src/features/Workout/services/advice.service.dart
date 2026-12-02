import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';
import 'package:performance_tracker/src/features/Workout/repositories/advice.repository.dart';

/// Coaching advices, stored by the backend as a flat list and grouped here
/// by status for display.
class AdviceService {
  final AdviceRepository _repository = locator<AdviceRepository>();

  List<Advice>? _advices;

  static const titles = {
    AdviceStatus.onGoing: 'On Going',
    AdviceStatus.worked: 'Worked',
    AdviceStatus.notWorked: 'Not Worked',
  };

  /// Every advice, newest first.
  Future<List<Advice>> fetchAdvices({bool refresh = false}) async {
    if (!refresh && _advices != null) return _advices!;
    _advices = await _repository.getAllAdvices();
    return _advices!;
  }

  /// One [AdviceSet] per status (on going, worked, not worked), even when
  /// empty.
  Future<List<AdviceSet>> fetchAllAdvices({bool refresh = false}) async {
    final advices = await fetchAdvices(refresh: refresh);
    return [
      for (final status in const [
        AdviceStatus.onGoing,
        AdviceStatus.worked,
        AdviceStatus.notWorked,
      ])
        _setOf(advices, status),
    ];
  }

  /// The advices with [status].
  Future<AdviceSet> getAdviceByStatus(AdviceStatus status) async {
    return _setOf(await fetchAdvices(), status);
  }

  AdviceSet _setOf(List<Advice> advices, AdviceStatus status) {
    final matching = advices.where((a) => a.status == status).toList();
    DateTime? lastUpdated;
    for (final a in matching) {
      if (a.date != null && (lastUpdated == null || a.date!.isAfter(lastUpdated))) {
        lastUpdated = a.date;
      }
    }
    return AdviceSet(
      lastUpdated: lastUpdated,
      title: titles[status]!,
      advices: matching,
      type: status,
    );
  }

  Future<Advice> createAdvice(Advice advice) async {
    final created = await _repository.addAdvice(advice);
    _advices?.insert(0, created);
    return created;
  }

  /// Moves [advice] to [status].
  Future<Advice> updateAdviceStatus(Advice advice, AdviceStatus status) async {
    final saved = await _repository.updateStatus(advice.id, status);
    advice.status = saved.status;
    return advice;
  }

  Future<void> removeAdvice(Advice advice) async {
    await _repository.deleteAdvice(advice.id);
    _advices?.removeWhere((a) => a.id == advice.id);
  }

  /// Removes every advice (the coach replaces them all at once).
  Future<void> clearAllAdvices() async {
    final advices = await fetchAdvices(refresh: true);
    await Future.wait(advices.map((a) => _repository.deleteAdvice(a.id)));
    _advices = [];
  }

  /// Forgets cached advices (on sign-out).
  void invalidate() {
    _advices = null;
  }
}
