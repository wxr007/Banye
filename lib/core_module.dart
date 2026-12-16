import 'package:flutter_modular/flutter_modular.dart';
import 'package:banye/pages/collect/collect_controller.dart';
import 'package:banye/pages/download/download_controller.dart';
import 'package:banye/pages/history/history_controller.dart';
import 'package:banye/pages/my/my_controller.dart';
import 'package:banye/pages/popular/popular_controller.dart';
import 'package:banye/pages/timeline/timeline_controller.dart';
import 'package:banye/plugins/plugins_controller.dart';
import 'package:banye/repositories/collect_crud_repository.dart';
import 'package:banye/repositories/collect_repository.dart';
import 'package:banye/repositories/download_repository.dart';
import 'package:banye/repositories/danmaku_shield_repository.dart';
import 'package:banye/repositories/history_repository.dart';
import 'package:banye/repositories/search_history_repository.dart';
import 'package:banye/services/backup/local_backup_service.dart';
import 'package:banye/services/download/download_manager.dart';
import 'package:banye/services/player/audio_controller.dart';
import 'package:banye/services/player/history_playback_service.dart';
import 'package:banye/services/shaders/shader_asset_service.dart';
import 'package:banye/services/sync/danmaku_shield_sync_service.dart';
import 'package:banye/services/sync/webdav.dart';

/// Root-owned application data and cross-feature coordinators.
///
/// This module intentionally has no path, so its registrations live for the
/// whole application. Page and feature-local state belongs in route `provide`
/// callbacks or path-bearing modules instead.
final coreModule = createModule(
  register: (c) {
    c
      // Repository layer.
      ..addSingleton<ICollectRepository>(CollectRepository.new)
      ..addSingleton<ISearchHistoryRepository>(SearchHistoryRepository.new)
      ..addSingleton<ICollectCrudRepository>(CollectCrudRepository.new)
      ..addSingleton<IHistoryRepository>(HistoryRepository.new)
      ..addSingleton<IDownloadRepository>(DownloadRepository.new)
      ..addSingleton<IDanmakuShieldRepository>(DanmakuShieldRepository.new)
      // Service layer.
      ..addSingleton<IDownloadManager>(DownloadManager.new)
      ..addSingleton<AudioController>(AudioController.new)
      ..addSingleton<HistoryPlaybackService>(HistoryPlaybackService.new)
      ..addSingleton<ShaderAssetService>(ShaderAssetService.new)
      ..addSingleton<WebDav>(WebDav.new)
      ..addSingleton<LocalBackupService>(LocalBackupService.new)
      ..addSingleton<DanmakuShieldSyncService>(DanmakuShieldSyncService.new)
      // Cross-feature state and coordinators.
      ..addSingleton<PluginsController>(PluginsController.new)
      ..addSingleton<CollectController>(CollectController.new)
      ..addSingleton<HistoryController>(HistoryController.new)
      ..addSingleton<MyController>(MyController.new)
      ..addSingleton<DownloadController>(
        (
          IDownloadRepository repository,
          IDownloadManager manager,
          PluginsController plugins,
        ) => DownloadController(repository, manager, plugins),
      )
      // Tab content state must outlive the shell. Deep links replace the root stack and dispose the `/tab` module;
      // keeping these controllers here preserves data and scroll positions when Popular and Timeline are reopened.
      ..addSingleton<PopularController>(PopularController.new)
      ..addSingleton<TimelineController>(TimelineController.new);
  },
);
