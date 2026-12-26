import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/local_date.dart';
import '../data/local/app_database.dart';
import '../data/remote/supabase_config.dart';
import '../data/remote/supabase_remote_source.dart';
import '../data/repositories/folder_repository.dart';
import '../data/repositories/search_export_repository.dart';
import '../data/repositories/task_repository.dart';
import '../data/sync/connectivity_monitor.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_status.dart';
import '../platform/capture_bridge.dart';
import '../platform/reminder_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final connectivityMonitorProvider = Provider<ConnectivityMonitor>((ref) {
  final monitor = ConnectivityMonitor();
  ref.onDispose(() => monitor.dispose());
  return monitor;
});

final remoteDataSourceProvider = Provider<RemoteSyncDataSource?>((ref) {
  if (!SupabaseConfig.isConfigured) return null;
  try {
    return SupabaseRemoteDataSource(Supabase.instance.client);
  } catch (_) {
    return null;
  }
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  if (!SupabaseConfig.isConfigured) return const Stream<AuthState>.empty();
  return Supabase.instance.client.auth.onAuthStateChange;
});

final currentUserIdProvider = Provider<String>((ref) {
  final session = ref.watch(authStateProvider).valueOrNull?.session;
  return session?.user.id ?? AppDatabase.localFallbackUserId;
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    db: ref.watch(appDatabaseProvider),
    remote: ref.watch(remoteDataSourceProvider),
    connectivity: ref.watch(connectivityMonitorProvider),
  );
  ref.onDispose(() => engine.dispose());
  return engine;
});

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final engine = ref.watch(syncEngineProvider);
  return engine.statusStream;
});

final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService());

final captureBridgeProvider = Provider<CaptureBridge>((ref) {
  final bridge = CaptureBridge();
  ref.onDispose(() => bridge.dispose());
  return bridge;
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final reminders = ref.watch(reminderServiceProvider);
  return TaskRepository(
    db: ref.watch(appDatabaseProvider),
    syncEngine: ref.watch(syncEngineProvider),
    userIdProvider: () => ref.read(currentUserIdProvider),
    onTaskScheduled: reminders.scheduleForTask,
    onTaskCompletedOrSkipped: reminders.cancelForTaskDate,
  );
});

final folderRepositoryProvider = Provider<FolderRepository>((ref) {
  return FolderRepository(
    db: ref.watch(appDatabaseProvider),
    syncEngine: ref.watch(syncEngineProvider),
    userIdProvider: () => ref.read(currentUserIdProvider),
  );
});

final searchExportRepositoryProvider = Provider<SearchExportRepository>((ref) {
  return SearchExportRepository(ref.watch(appDatabaseProvider));
});

final selectedDateProvider = StateProvider<String>((ref) => LocalDate.today());

final tasksForSelectedDateProvider = StreamProvider<List<TaskWithLog>>((ref) {
  final date = ref.watch(selectedDateProvider);
  return ref.watch(taskRepositoryProvider).watchTasksForDate(date);
});

final streakSummaryProvider = FutureProvider<StreakSummary>((ref) {
  ref.watch(tasksForSelectedDateProvider);
  return ref.watch(taskRepositoryProvider).computeStreakAndMomentum();
});

final foldersListProvider = StreamProvider<List<Folder>>((ref) {
  return ref.watch(folderRepositoryProvider).watchFolders();
});

final allItemsProvider = StreamProvider<List<Item>>((ref) {
  return ref.watch(folderRepositoryProvider).watchItems();
});

final selectedFolderIdProvider = StateProvider<String?>((ref) => null);
final selectedItemIdProvider = StateProvider<String?>((ref) => null);
final outboxCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchOutboxCount();
});
