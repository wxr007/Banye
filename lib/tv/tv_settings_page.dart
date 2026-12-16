import 'package:flutter/material.dart';
import 'package:banye/request/config/api_endpoints.dart';
import 'package:banye/services/storage/storage.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端设置页：播放偏好、规则管理入口、关于。
class TvSettingsPage extends StatefulWidget {
  const TvSettingsPage({super.key});

  @override
  State<TvSettingsPage> createState() => _TvSettingsPageState();
}

class _TvSettingsPageState extends State<TvSettingsPage> {
  bool _autoPlayNext = true;
  bool _playResume = true;
  bool _danmakuEnabledByDefault = false;

  @override
  void initState() {
    super.initState();
    _autoPlayNext = GStorage.getSetting(SettingsKeys.autoPlayNext);
    _playResume = GStorage.getSetting(SettingsKeys.playResume);
    _danmakuEnabledByDefault =
        GStorage.getSetting(SettingsKeys.danmakuEnabledByDefault);
  }

  Future<void> _toggle(
    SettingKey<bool> key,
    bool value,
    VoidCallback apply,
  ) async {
    apply();
    setState(() {});
    await GStorage.putSetting(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Scaffold(
      backgroundColor: TvColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                m.sp(24),
                m.sp(14),
                m.sp(24),
                m.sp(8),
              ),
              child: Row(
                children: [
                  TvPill(
                    onTap: () => Navigator.of(context).maybePop(),
                    padding: EdgeInsets.all(m.sp(10)),
                    child: Icon(Icons.arrow_back_rounded, size: m.sp(24)),
                  ),
                  SizedBox(width: m.sp(14)),
                  Text(
                    '设置',
                    style: TextStyle(
                      color: TvColors.text,
                      fontSize: m.sp(26),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  m.sp(28),
                  m.sp(6),
                  m.sp(28),
                  m.sp(32),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sectionTitle(m, '播放'),
                    _toggleRow(
                      m,
                      title: '自动连播下一集',
                      subtitle: '当前集播放结束后自动播放下一集',
                      value: _autoPlayNext,
                      autofocus: true,
                      onTap: () => _toggle(
                        SettingsKeys.autoPlayNext,
                        !_autoPlayNext,
                        () => _autoPlayNext = !_autoPlayNext,
                      ),
                    ),
                    _toggleRow(
                      m,
                      title: '续播上次进度',
                      subtitle: '再次打开番剧时从上次观看位置继续',
                      value: _playResume,
                      onTap: () => _toggle(
                        SettingsKeys.playResume,
                        !_playResume,
                        () => _playResume = !_playResume,
                      ),
                    ),
                    _toggleRow(
                      m,
                      title: '默认开启弹幕',
                      subtitle: '播放时自动加载并显示弹幕',
                      value: _danmakuEnabledByDefault,
                      onTap: () => _toggle(
                        SettingsKeys.danmakuEnabledByDefault,
                        !_danmakuEnabledByDefault,
                        () => _danmakuEnabledByDefault =
                            !_danmakuEnabledByDefault,
                      ),
                    ),
                    SizedBox(height: m.sp(14)),
                    _sectionTitle(m, '规则'),
                    _actionRow(
                      m,
                      icon: Icons.extension_rounded,
                      title: '规则管理',
                      subtitle: '查看已安装规则，从规则仓库安装或更新播放源',
                      onTap: () => openTvRules(context),
                    ),
                    SizedBox(height: m.sp(14)),
                    _sectionTitle(m, '关于'),
                    _infoRow(
                      m,
                      title: 'Banye · 电视模式',
                      subtitle: '版本 ${ApiEndpoints.version} · 参考 KazumiTV 的界面布局与遥控器操作逻辑',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(TvMetrics m, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: m.sp(10), top: m.sp(6)),
      child: Text(
        text,
        style: TextStyle(
          color: TvColors.textSecondary,
          fontSize: m.sp(15),
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _toggleRow(
    TvMetrics m, {
    required String title,
    required String subtitle,
    required bool value,
    required VoidCallback onTap,
    bool autofocus = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: m.sp(10)),
      child: TvFocusable(
        autofocus: autofocus,
        borderRadius: m.sp(14),
        onTap: onTap,
        child: Container(
          color: TvColors.surfaceContainerLow,
          padding: EdgeInsets.symmetric(
            horizontal: m.sp(20),
            vertical: m.sp(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: TvColors.text,
                        fontSize: m.sp(17),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: m.sp(4)),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: TvColors.textSecondary,
                        fontSize: m.sp(13),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: m.sp(16)),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.symmetric(
                  horizontal: m.sp(14),
                  vertical: m.sp(6),
                ),
                decoration: BoxDecoration(
                  color: value ? TvColors.primary : TvColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(m.sp(12)),
                ),
                child: Text(
                  value ? '开' : '关',
                  style: TextStyle(
                    color: value ? TvColors.background : TvColors.textSecondary,
                    fontSize: m.sp(15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionRow(
    TvMetrics m, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: m.sp(10)),
      child: TvFocusable(
        borderRadius: m.sp(14),
        onTap: onTap,
        child: Container(
          color: TvColors.surfaceContainerLow,
          padding: EdgeInsets.symmetric(
            horizontal: m.sp(20),
            vertical: m.sp(14),
          ),
          child: Row(
            children: [
              Icon(icon, color: TvColors.primary, size: m.sp(24)),
              SizedBox(width: m.sp(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: TvColors.text,
                        fontSize: m.sp(17),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: m.sp(4)),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: TvColors.textSecondary,
                        fontSize: m.sp(13),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: TvColors.textSecondary,
                size: m.sp(24),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(
    TvMetrics m, {
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: m.sp(20),
        vertical: m.sp(14),
      ),
      decoration: BoxDecoration(
        color: TvColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(m.sp(14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: TvColors.text,
              fontSize: m.sp(17),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: m.sp(4)),
          Text(
            subtitle,
            style: TextStyle(
              color: TvColors.textSecondary,
              fontSize: m.sp(13),
            ),
          ),
        ],
      ),
    );
  }
}