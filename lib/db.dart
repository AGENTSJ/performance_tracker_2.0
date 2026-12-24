import 'package:hive_flutter/adapters.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/key.model.dart';
import 'package:performance_tracker/core/models/log.model.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Coach/models/AiResponse.model.dart';
import 'package:performance_tracker/src/features/Coach/models/report.model.dart';
import 'package:performance_tracker/src/features/Journal/models/journalBook.model.dart';

/// Local Hive boxes of data that stays on the device: the journal and AI data
/// (coach chats, reports, AI day comments, API keys) plus app logs. The data
/// that syncs with the backend lives in the sync boxes (see [SyncCollection]).
///
/// Boxes of the old local-only version (foods, days, workouts, ...) are no
/// longer opened; their files are left on disk untouched.
enum Collections {
  conversations('conversations'),
  reports('reports'),
  journal('journal'),
  key('key'),
  logs('logs'),
  dayComments('dayComments');

  final String value;
  const Collections(this.value);
}

Future<void> setupHiveDb() async {
  await Hive.initFlutter();

  // Type ids of removed cloud models (0, 2, 3, 5, 6, 9-24, 36-39) must not be
  // reused: their old boxes are still on disk.
  Hive.registerAdapter(MacroNutrientsAdapter());
  Hive.registerAdapter(DayCommentsAdapter());
  Hive.registerAdapter(GeneratedCommentAdapter());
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

  await Hive.openBox<AiChatContent>(Collections.conversations.value);
  await Hive.openBox<Report>(Collections.reports.value);
  await Hive.openBox<JournalBook>(Collections.journal.value);
  await Hive.openBox<SecretAppKey>(Collections.key.value);
  await Hive.openBox<LogModel>(Collections.logs.value);
  await Hive.openBox<DayComments>(Collections.dayComments.value);
  await openSyncBoxes();
}
