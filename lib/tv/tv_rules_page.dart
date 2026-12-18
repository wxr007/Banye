import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/modules/plugin/plugin_http_module.dart';
import 'package:banye/pages/plugin_editor/plugin_update_actions.dart';
import 'package:banye/plugins/plugins.dart';
import 'package:banye/plugins/plugins_controller.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端规则管理：已安装规则与规则仓库分为两个页签，各自独立滚动。
class TvRulesPage extends StatefulWidget {
  const TvRulesPage({super.key});

  @override
  State<TvRulesPage> createState() => _TvRulesPageState();
}

class _TvRulesPageState extends State<TvRulesPage> {
  late final PluginsController _controller;
  final Set<String> _installing = <String>{};
  final FocusNode _installedTabFocus =
      FocusNode(debugLabel: 'tv-rules-tab-installed');
  final FocusNode _catalogTabFocus =
      FocusNode(debugLabel: 'tv-rules-tab-catalog');
  final FocusNode _installedFirstFocus =
      FocusNode(debugLabel: 'tv-rules-installed-first');
  final FocusNode _catalogFirstFocus =
      FocusNode(debugLabel: 'tv-rules-catalog-first');
  final ScrollController _installedScroll = ScrollController();
  final ScrollController _catalogScroll = ScrollController();
  bool _loading = true;
  bool _failed = false;
  bool _deleting = false;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = inject<PluginsController>();
    _tabIndex = _controller.pluginList.isEmpty ? 1 : 0;
    unawaited(_loadCatalog());
    _focusTabContent(_tabIndex);
  }

  @override
  void dispose() {
    _installedTabFocus.dispose();
    _catalogTabFocus.dispose();
    _installedFirstFocus.dispose();
    _catalogFirstFocus.dispose();
    _installedScroll.dispose();
    _catalogScroll.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog({bool force = false}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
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
    if (mounted && _tabIndex == 1) {
      _focusTabContent(1);
    }
  }

  void _focusTabContent(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tabIndex != index) return;
      if (index == 0) {
        if (_installedFirstFocus.context != null) {
          _installedFirstFocus.requestFocus();
        } else if (_installedTabFocus.context != null) {
          _installedTabFocus.requestFocus();
        }
      } else {
        if (_catalogFirstFocus.context != null) {
          _catalogFirstFocus.requestFocus();
        } else if (_catalogTabFocus.context != null) {
          _catalogTabFocus.requestFocus();
        }
      }
    });
  }

  void _selectTab(int index) {
    if (_tabIndex == index) return;
    setState(() => _tabIndex = index);
    _focusTabContent(index);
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

  Future<void> _confirmDelete(Plugin plugin) async {
    if (_deleting) return;
    final confirmed = await showTvConfirmDialog(
      context,
      title: '删除规则「${plugin.name}」？',
      message: '删除后可在「规则仓库」页签中重新安装。',
      confirmLabel: '删除',
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await _controller.removePlugins({plugin.name});
      if (!mounted) return;
      KazumiDialog.showToast(
        message: '已删除规则「${plugin.name}」',
        context: context,
      );
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(message: '删除规则失败', context: context);
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
        if (_tabIndex == 0) {
          _focusTabContent(0);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Scaffold(
      backgroundColor: TvColors.background,
      body: SafeArea(
        child: Observer(
          builder: (context) {
            final List<Plugin> installed = _controller.pluginList.toList();
            final List<PluginHTTPItem> catalog =
                _controller.pluginHTTPList.toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopBar(context, m, installed, catalog),
                Expanded(
                  child: _tabIndex == 0
                      ? _buildInstalledTab(context, m, installed)
                      : _buildCatalogTab(context, m, catalog),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    TvMetrics m,
    List<Plugin> installed,
    List<PluginHTTPItem> catalog,
  ) {
    return Padding(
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
          SizedBox(width: m.sp(26)),
          _buildTabPill(
            m,
            focusNode: _installedTabFocus,
            label: '已安装规则 (${installed.length})',
            icon: Icons.checklist_rounded,
            selected: _tabIndex == 0,
            onTap: () => _selectTab(0),
          ),
          SizedBox(width: m.sp(8)),
          _buildTabPill(
            m,
            focusNode: _catalogTabFocus,
            label: '规则仓库 (${catalog.length})',
            icon: Icons.storefront_rounded,
            selected: _tabIndex == 1,
            onTap: () => _selectTab(1),
          ),
          const Spacer(),
          if (_tabIndex == 1)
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
    );
  }

  Widget _buildTabPill(
    TvMetrics m, {
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return TvPill(
      focusNode: focusNode,
      selected: selected,
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: m.sp(16),
        vertical: m.sp(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: m.sp(19)),
          SizedBox(width: m.sp(7)),
          Text(
            label,
            style: TextStyle(
              fontSize: m.sp(15),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstalledTab(
    BuildContext context,
    TvMetrics m,
    List<Plugin> installed,
  ) {
    if (installed.isEmpty) {
      return const TvMessageCard(
        icon: Icons.extension_off_rounded,
        title: '还没有安装规则',
        subtitle: '切换到「规则仓库」页签，按确定键安装至少一条规则',
      );
    }
    return ListView.separated(
      controller: _installedScroll,
      padding: EdgeInsets.fromLTRB(
        m.sp(28),
        m.sp(6),
        m.sp(28),
        m.sp(40),
      ),
      physics: const ClampingScrollPhysics(),
      cacheExtent: m.sp(360),
      itemCount: installed.length,
      separatorBuilder: (_, __) => SizedBox(height: m.sp(8)),
      itemBuilder: (context, index) =>
          _buildInstalledRow(m, installed[index], index),
    );
  }

  Widget _buildInstalledRow(TvMetrics m, Plugin plugin, int index) {
    return TvFocusable(
      focusNode: index == 0 ? _installedFirstFocus : null,
      borderRadius: m.sp(12),
      onTap: () => _confirmDelete(plugin),
      child: Container(
        color: TvColors.surfaceContainerLow,
        padding: EdgeInsets.symmetric(
          horizontal: m.sp(18),
          vertical: m.sp(12),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    plugin.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: TvColors.text,
                      fontSize: m.sp(16),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (plugin.version.isNotEmpty) ...[
                    SizedBox(height: m.sp(2)),
                    Text(
                      'v${plugin.version}',
                      style: TextStyle(
                        color: TvColors.textSecondary,
                        fontSize: m.sp(13),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: m.sp(12)),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: m.sp(12),
                vertical: m.sp(7),
              ),
              decoration: BoxDecoration(
                color: TvColors.surfaceContainer,
                borderRadius: BorderRadius.circular(m.sp(10)),
                border: Border.all(
                  color: const Color(0xFFFF8A80).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    size: m.sp(17),
                    color: const Color(0xFFFF8A80),
                  ),
                  SizedBox(width: m.sp(6)),
                  Text(
                    '删除',
                    style: TextStyle(
                      color: const Color(0xFFFF8A80),
                      fontSize: m.sp(14),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalogTab(
    BuildContext context,
    TvMetrics m,
    List<PluginHTTPItem> catalog,
  ) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: TvColors.primary),
      );
    }
    if (_failed && catalog.isEmpty) {
      return TvMessageCard(
        icon: Icons.cloud_off_rounded,
        title: '规则仓库加载失败',
        subtitle: '请检查网络后按确定键重试',
        actionLabel: '重试',
        onTap: () => _loadCatalog(force: true),
      );
    }
    if (catalog.isEmpty) {
      return TvMessageCard(
        icon: Icons.inbox_rounded,
        title: '仓库暂无规则',
        subtitle: '按确定键重新加载规则仓库',
        actionLabel: '刷新',
        onTap: () => _loadCatalog(force: true),
      );
    }
    return ListView.separated(
      controller: _catalogScroll,
      padding: EdgeInsets.fromLTRB(
        m.sp(28),
        m.sp(6),
        m.sp(28),
        m.sp(40),
      ),
      physics: const ClampingScrollPhysics(),
      cacheExtent: m.sp(360),
      itemCount: catalog.length,
      separatorBuilder: (_, __) => SizedBox(height: m.sp(8)),
      itemBuilder: (context, index) =>
          _buildCatalogRow(context, m, catalog[index], index),
    );
  }

  Widget _buildCatalogRow(
    BuildContext context,
    TvMetrics m,
    PluginHTTPItem item,
    int index,
  ) {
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
      focusNode: index == 0 ? _catalogFirstFocus : null,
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
