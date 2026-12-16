import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/modules/plugin/plugin_http_module.dart';
import 'package:banye/pages/plugin_editor/plugin_update_actions.dart';
import 'package:banye/plugins/plugins.dart';
import 'package:banye/plugins/plugins_controller.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端规则管理：已安装规则列表 + 规则仓库（安装/更新）。
class TvRulesPage extends StatefulWidget {
  const TvRulesPage({super.key});

  @override
  State<TvRulesPage> createState() => _TvRulesPageState();
}

class _TvRulesPageState extends State<TvRulesPage> {
  late final PluginsController _controller;
  final Set<String> _installing = <String>{};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = inject<PluginsController>();
    unawaited(_loadCatalog());
  }

  Future<void> _loadCatalog({bool force = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      if (force) {
        await _controller.refreshPluginCatalog();
      } else {
        await _controller.ensurePluginCatalog();
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _install(PluginHTTPItem item) async {
    if (_installing.contains(item.name)) return;
    final status = _controller.pluginStatus(item);
    if (status == PluginCatalogItemStatus.installed) return;
    setState(() => _installing.add(item.name));
    try {
      await updatePluginWithFeedback(
        _controller,
        item.name,
        installing: status == PluginCatalogItemStatus.install,
      );
    } finally {
      if (mounted) {
        setState(() => _installing.remove(item.name));
      }
    }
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
                    '规则管理',
                    style: TextStyle(
                      color: TvColors.text,
                      fontSize: m.sp(26),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TvPill(
                    onTap: _loading ? null : () => _loadCatalog(force: true),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(16),
                      vertical: m.sp(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded, size: m.sp(19)),
                        SizedBox(width: m.sp(6)),
                        Text(
                          '刷新仓库',
                          style: TextStyle(
                            fontSize: m.sp(15),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Observer(
                builder: (context) {
                  final List<Plugin> installed =
                      _controller.pluginList.toList();
                  final List<PluginHTTPItem> catalog =
                      _controller.pluginHTTPList.toList();
                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      m.sp(28),
                      m.sp(6),
                      m.sp(28),
                      m.sp(32),
                    ),
                    physics: const ClampingScrollPhysics(),
                    children: [
                      _sectionTitle(m, '已安装规则（${installed.length}）'),
                      if (installed.isEmpty)
                        _hintText(m, '还没有安装规则，请在下方「规则仓库」安装至少一条规则。')
                      else
                        for (final plugin in installed)
                          Padding(
                            padding: EdgeInsets.only(bottom: m.sp(8)),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: m.sp(18),
                                vertical: m.sp(12),
                              ),
                              decoration: BoxDecoration(
                                color: TvColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(m.sp(12)),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: TvColors.primary,
                                    size: m.sp(20),
                                  ),
                                  SizedBox(width: m.sp(12)),
                                  Expanded(
                                    child: Text(
                                      plugin.name,
                                      style: TextStyle(
                                        color: TvColors.text,
                                        fontSize: m.sp(16),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'v${plugin.version}',
                                    style: TextStyle(
                                      color: TvColors.textSecondary,
                                      fontSize: m.sp(13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      SizedBox(height: m.sp(18)),
                      _sectionTitle(m, '规则仓库（${catalog.length}）'),
                      if (_loading)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: m.sp(30)),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: TvColors.primary,
                            ),
                          ),
                        )
                      else if (_failed && catalog.isEmpty)
                        TvMessageCard(
                          icon: Icons.cloud_off_rounded,
                          title: '规则仓库加载失败',
                          subtitle: '请检查网络后按确定键重试',
                          actionLabel: '重试',
                          onTap: () => _loadCatalog(force: true),
                        )
                      else if (catalog.isEmpty)
                        _hintText(m, '仓库暂无规则')
                      else
                        for (var i = 0; i < catalog.length; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: m.sp(8)),
                            child: _buildCatalogRow(
                              context,
                              m,
                              catalog[i],
                              autofocus: i == 0,
                            ),
                          ),
                    ],
                  );
                },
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

  Widget _hintText(TvMetrics m, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.sp(10)),
      child: Text(
        text,
        style: TextStyle(
          color: TvColors.textSecondary,
          fontSize: m.sp(15),
        ),
      ),
    );
  }

  Widget _buildCatalogRow(
    BuildContext context,
    TvMetrics m,
    PluginHTTPItem item, {
    required bool autofocus,
  }) {
    final status = _controller.pluginStatus(item);
    final bool installing = _installing.contains(item.name);
    final bool installed = status == PluginCatalogItemStatus.installed;
    final String actionLabel = installing
        ? '处理中…'
        : switch (status) {
            PluginCatalogItemStatus.install => '安装',
            PluginCatalogItemStatus.installed => '已安装',
            PluginCatalogItemStatus.update => '更新',
          };
    final bool highlight = !installed;
    return TvFocusable(
      autofocus: autofocus,
      borderRadius: m.sp(12),
      onTap: installed || installing ? null : () => _install(item),
      child: Container(
        color: TvColors.surfaceContainerLow,
        padding: EdgeInsets.symmetric(
          horizontal: m.sp(18),
          vertical: m.sp(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: TextStyle(
                      color: TvColors.text,
                      fontSize: m.sp(16),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: m.sp(3)),
                  Text(
                    '${item.author} · v${item.version}'
                    '${item.directConnection ? ' · 直连' : ''}'
                    '${item.type.isNotEmpty ? ' · ${item.type}' : ''}',
                    style: TextStyle(
                      color: TvColors.textSecondary,
                      fontSize: m.sp(13),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: m.sp(14)),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: m.sp(14),
                vertical: m.sp(7),
              ),
              decoration: BoxDecoration(
                color: highlight
                    ? TvColors.primaryContainer
                    : TvColors.surfaceContainer,
                borderRadius: BorderRadius.circular(m.sp(10)),
              ),
              child: Text(
                actionLabel,
                style: TextStyle(
                  color: highlight
                      ? TvColors.onPrimaryContainer
                      : TvColors.textSecondary,
                  fontSize: m.sp(14),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}