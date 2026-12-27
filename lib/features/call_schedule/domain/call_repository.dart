import 'call_models.dart';

abstract interface class CallRepository {
  Future<CallMailbox> mailbox();

  Future<List<CallEvent>> events({
    required DateTime from,
    required DateTime to,
    required String calendarId,
  });

  Future<void> create(CallDraft draft, {required String calendarId});

  Future<Map<String, int>> fileCounts(DateTime from, DateTime to);

  Future<List<CallDayFile>> files(DateTime day);

  Future<CallDayFile> uploadFile(DateTime day, CallLocalFile file);

  Future<CallDocument> downloadFile(DateTime day, CallDayFile file);

  Future<void> deleteFile(DateTime day, String id);
}
