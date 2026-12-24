import 'dart:convert';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:path_provider/path_provider.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/src/features/Journal/models/journalBook.model.dart';
import 'package:performance_tracker/src/features/Coach/repositories/conversation.respository.dart';
import 'package:performance_tracker/src/features/Journal/services/journal.service.dart';
import 'package:performance_tracker/src/features/Coach/services/report.service.dart';
import 'package:performance_tracker/src/features/Coach/models/AiResponse.model.dart';
import 'package:performance_tracker/src/features/Coach/models/report.model.dart';
import 'package:permission_handler/permission_handler.dart';

/// Backup and restore of the data kept on this device: coach conversations,
/// reports and the journal.
///
/// Nutrition, training, goals, journeys and advices sync with the backend
/// (see SyncService), so they are neither exported nor restored here. Restoring a backup made by
/// the old local-only app restores its local parts and ignores the rest.
class DataService {
  final reportService = locator<ReportService>();
  final journalService = locator<JournalService>();
  final _convoRepo = locator<ConversationRepository>();

  Future<void> restoreBackUp(dynamic oldData) async {
    if (oldData is! Map<String, dynamic> || oldData['objectStore'] != null) {
      // The old web app's format held only workouts, which are cloud data now.
      Fluttertoast.showToast(msg: "This backup has no on-device data to restore");
      return;
    }
    Fluttertoast.showToast(msg: "Started importing");
    try {
      final data = LocalBackup.fromJson(oldData);
      await Future.wait([
        // Conversations
        () async {
          if (data.conversations.isEmpty) return;
          await _convoRepo.clearAllChats();
          for (var convo in data.conversations) {
            await _convoRepo.addConversation(convo);
          }
        }(),
        // Reports
        () async {
          if (data.reports.isEmpty) return;
          await reportService.clearAllReports();
          for (var report in data.reports) {
            await reportService.createReport(report);
          }
        }(),
        // Journal
        () async {
          final book = data.journalBook;
          for (var journal in book?.journals ?? <Journal>[]) {
            await journalService.addJournal(journal, book?.password ?? '');
          }
        }(),
      ]);
      Fluttertoast.showToast(msg: "Importing finished");
    } catch (e) {
      Fluttertoast.showToast(msg: "An error has occur ${e.toString()}");
    }
  }

  Future<void> exportData() async {
    Fluttertoast.showToast(msg: "Preparing to download file");
    try {
      final backup = LocalBackup(
        conversations: _convoRepo.getAllConversations(),
        reports: reportService.fetchAllReports(),
        journalBook: journalService.getJournalBook(),
        version: '2',
      );
      await saveJsonToFile(backup.toJson(), "PerformanceTracker");
    } catch (e) {
      Fluttertoast.showToast(msg: 'An error has occur $e');
    }
  }
}

/// The on-device data in a backup file. Keys match the old full backup, so
/// old files restore their local parts.
class LocalBackup {
  List<AiChatContent> conversations;
  List<Report> reports;
  JournalBook? journalBook;
  String version;

  LocalBackup({
    required this.conversations,
    required this.reports,
    required this.journalBook,
    required this.version,
  });

  Map<String, dynamic> toJson() {
    return {
      "version": version,
      "conversations": conversations.map((conv) => conv.toJson()).toList(),
      "reports": reports.map((report) => report.toJson()).toList(),
      "journalBook": journalBook?.toJson(),
    };
  }

  factory LocalBackup.fromJson(Map<String, dynamic> map) {
    return LocalBackup(
      conversations: ((map['conversations'] as List<dynamic>?) ?? [])
          .map((e) => AiChatContent.fromJson(e as Map<String, dynamic>))
          .toList(),
      reports: ((map['reports'] as List<dynamic>?) ?? [])
          .map((e) => Report.fromJson(e as Map<String, dynamic>))
          .toList(),
      journalBook: map['journalBook'] != null
          ? JournalBook.fromJson(map['journalBook'] as Map<String, dynamic>)
          : null,
      version: map['version'] as String? ?? '',
    );
  }
}

Future<void> saveJsonToFile(Map<String, dynamic> data, String fileName) async {
  // Request storage permission
  var status = await Permission.storage.request();
  if (!status.isGranted) {
    throw (Exception('No access to storage'));
  }

  String jsonString = jsonEncode(data);
  final directory = await getApplicationDocumentsDirectory();
  String filePath = '${directory.path}/$fileName.json';
  File file = File(filePath);
  await file.writeAsString(jsonString);

  Fluttertoast.showToast(msg: "File has been downloaded in $filePath");
}
