import 'dart:io';

import 'package:flutter/services.dart';
import 'package:banye/services/storage/storage.dart';

/// 电视端运行模式检测。
///
/// 优先使用原生通道判断设备是否为 Android TV（电视 / Leanback 特性或电视
/// UI 模式），也可以在非电视设备上通过 `--dart-define=BANYE_TV=true` 或
/// 设置里的「强制电视模式」开关手动启用，方便在模拟器/桌面上调试电视界面。
class TvMode {
  TvMode._();

  static const SettingKey<bool> forceTv = SettingKey<bool>(
    'tvMode',
    false,
    group: SettingGroup.misc,
  );

  static const MethodChannel _channel =
      MethodChannel('com.patch.banye/device');

  static bool _isTv = false;

  static bool get isTv => _isTv;

  /// 在存储初始化完成后调用一次。
  static Future<bool> detect() async {
    if (const bool.fromEnvironment('BANYE_TV', defaultValue: false)) {
      _isTv = true;
      return true;
    }
    if (GStorage.getSetting(forceTv)) {
      _isTv = true;
      return true;
    }
    if (!Platform.isAndroid) {
      _isTv = false;
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>('isTelevision');
      _isTv = result ?? false;
    } catch (_) {
      _isTv = false;
    }
    return _isTv;
  }
}