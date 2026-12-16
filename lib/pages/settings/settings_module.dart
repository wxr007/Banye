import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:banye/pages/about/about_module.dart';
import 'package:banye/pages/download/download_page_module.dart';
import 'package:banye/pages/history/history_module.dart';
import 'package:banye/pages/logs/logs_page.dart';
import 'package:banye/pages/plugin_editor/plugin_module.dart';
import 'package:banye/pages/settings/danmaku/danmaku_module.dart';
import 'package:banye/pages/settings/decoder_settings.dart';
import 'package:banye/pages/settings/displaymode_settings.dart';
import 'package:banye/pages/settings/download_settings.dart';
import 'package:banye/pages/settings/interface_settings.dart';
import 'package:banye/pages/settings/keyboard_settings.dart';
import 'package:banye/pages/settings/low_memory_mode_settings.dart';
import 'package:banye/pages/settings/player_settings.dart';
import 'package:banye/pages/settings/proxy/proxy_module.dart';
import 'package:banye/pages/settings/renderer_settings.dart';
import 'package:banye/pages/settings/settings_page.dart';
import 'package:banye/pages/settings/storage_settings.dart';
import 'package:banye/pages/settings/super_resolution_settings.dart';
import 'package:banye/pages/settings/sync/bangumi_sync_page.dart';
import 'package:banye/pages/settings/sync/sync_settings_page.dart';
import 'package:banye/pages/settings/sync/webdav_sync_page.dart';
import 'package:banye/pages/settings/theme_settings_page.dart';
import 'package:banye/pages/settings/update_settings.dart';
import 'package:banye/request/config/api_endpoints.dart';
import 'package:banye/services/sync/danmaku_shield_sync_service.dart';

final settingsModule = createModule(
  path: '/settings',
  register: (c) {
    c.route(
      '/',
      child: (context, state) => SettingsPage(location: state.uri.path),
      children: (sub) {
        sub
          ..route('/', child: (context, state) => const SettingsIndexPage())
          ..route('/sync', child: (context, state) => const SyncSettingsPage())
          ..route('/bangumi/',
              child: (context, state) => const BangumiSyncPage())
          ..route('/webdav/',
              child: (context, state) => WebDavSyncPage(
                    danmakuShieldSync: inject<DanmakuShieldSyncService>(),
                  ))
          ..route(
            '/update',
            child: (context, state) => const UpdateSettingsPage(),
          )
          ..route('/storage',
              child: (context, state) => const StorageSettingsPage())
          ..route('/storage/logs', child: (context, state) => const LogsPage())
          ..route('/theme',
              child: (context, state) => const ThemeSettingsPage())
          ..route(
            '/theme/display',
            child: (context, state) => const SetDisplayMode(),
          )
          ..route(
            '/keyboard',
            child: (context, state) => const KeyboardSettingsPage(),
          )
          ..route('/player',
              child: (context, state) => const PlayerSettingsPage())
          ..route(
            '/player/decoder',
            child: (context, state) => const DecoderSettings(),
          )
          ..route(
            '/player/renderer',
            child: (context, state) => const RendererSettings(),
          )
          ..route(
            '/interface',
            child: (context, state) => const InterfaceSettingsPage(),
          )
          ..module(proxyModule)
          ..route(
            '/player/super',
            child: (context, state) => const SuperResolutionSettings(),
          )
          ..route(
            '/player/low-memory',
            child: (context, state) => const LowMemoryModeSettingsPage(),
          )
          ..module(aboutModule)
          ..module(pluginModule)
          ..module(danmakuModule)
          ..route(
            '/download-settings',
            child: (context, state) => const DownloadSettingsPage(),
          );
      },
    );
    c
      // 注册成根路由：许可浏览页要能盖住设置外壳。
      ..route(
        '/about/license',
        child: (context, state) => const LicensePage(
          applicationName: 'Banye',
          applicationVersion: ApiEndpoints.version,
          applicationLegalese: 'Banye · GNU General Public License v3.0',
        ),
      )
      ..module(historyModule)
      ..module(downloadModule);
  },
);
