import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/bean/card/network_img_layer.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/modules/bangumi/bangumi_tag.dart';
import 'package:banye/modules/collect/collect_type.dart';
import 'package:banye/modules/search/plugin_search_module.dart';
import 'package:banye/pages/collect/collect_controller.dart';
import 'package:banye/pages/info/info_controller.dart';
import 'package:banye/pages/video/video_playback_args.dart';
import 'package:banye/plugins/plugins.dart';
import 'package:banye/plugins/plugins_controller.dart';
import 'package:banye/services/plugin/plugin_search_service.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

class TvSourceSelection {
  const TvSourceSelection({required this.plugin, required this.item});

  final Plugin plugin;
  final SearchItem item;
}

class _SourceGroup {
  const _SourceGroup(this.plugin, this.status, this.items);

  final Plugin plugin;
  final PluginSearchStatus status;
  final List<SearchItem> items;
}

/// 电视端番剧详情页：海报 + 信息 + 简介 + 开始观看（搜索播放源）+ 追番状态。
class TvInfoPage extends StatefulWidget {
  const TvInfoPage({super.key, required this.bangumi});

  final BangumiItem bangumi;

  @override
  State<TvInfoPage> createState() => _TvInfoPageState();
}

class _TvInfoPageState extends State<TvInfoPage> {
  late final InfoController _infoController;
  late final PluginsController _pluginsController;
  late final CollectController _collectController;
  final ScrollController _scrollController = ScrollController();

  /// 连续按方向键时以动画目标为基准累加，避免滚动途中按键被吞掉。
  double? _scrollTarget;
  bool _loadingPlaylist = false;

  BangumiItem get _item => _infoController.bangumiItem;

  @override
  void initState() {
    super.initState();
    _collectController = inject<CollectController>();
    _pluginsController = inject<PluginsController>();
    _infoController = InfoController(_collectController);
    _infoController.bangumiItem = widget.bangumi;
    unawaited(_loadInfo());
  }

  @override
  void dispose() {
    _infoController.characterList.clear();
    _infoController.clearComments();
    _infoController.clearEpisodes();
    _infoController.staffList.clear();
    _infoController.clearRelations();
    _infoController.pluginSearchResponseList.clear();
    _scrollController.dispose();
    super.dispose();
  }

  /// 详情页只有返回、开始观看、追番状态三个可聚焦控件，简介长文本无法靠焦点
  /// 移动滚入可见区域；这里让方向键上/下直接滚动页面，到边界时再交还焦点遍历。
  KeyEventResult _handleScrollKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    final double direction;
    if (key == LogicalKeyboardKey.arrowDown) {
      direction = 1;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      direction = -1;
    } else {
      return KeyEventResult.ignored;
    }
    if (!_scrollController.hasClients) return KeyEventResult.ignored;
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      return KeyEventResult.ignored;
    }
    final double step = TvMetrics.of(context).sp(110);
    final double base = _scrollTarget ?? position.pixels;
    final double target = (base + direction * step)
        .clamp(0.0, position.maxScrollExtent)
        .toDouble();
    if ((target - base).abs() < 0.5) {
      return KeyEventResult.ignored;
    }
    _scrollTarget = target;
    _scrollController
        .animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        )
        .whenComplete(() {
          if (_scrollTarget == target) _scrollTarget = null;
        });
    return KeyEventResult.handled;
  }

  Future<void> _loadInfo() async {
    try {
      await _infoController.queryBangumiInfoByID(widget.bangumi.id, type: 'update');
    } catch (_) {
      // 详情补全失败时仍然展示列表里已有的基础信息。
    }
    if (mounted) setState(() {});
  }

  String get _title {
    final String cn = _item.nameCn.trim();
    return cn.isNotEmpty ? cn : _item.name;
  }

  Future<void> _startWatching() async {
    if (_pluginsController.pluginList.isEmpty) {
      KazumiDialog.showToast(
        message: '还没有规则，请先到「设置 → 规则管理」添加规则',
        context: context,
      );
      return;
    }
    final String keyword = _title;
    final searchService = PluginSearchService(
      infoController: _infoController,
      pluginsController: _pluginsController,
    );
    unawaited(searchService.queryAllSource(keyword));
    final TvSourceSelection? selection = await showDialog<TvSourceSelection>(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogContext) => _TvSourceDialog(
        infoController: _infoController,
        pluginsController: _pluginsController,
        keyword: keyword,
        searchService: searchService,
      ),
    );
    if (!mounted || selection == null) return;
    await _openSelection(selection);
  }

  Future<void> _openSelection(TvSourceSelection selection) async {
    if (_loadingPlaylist) return;
    setState(() => _loadingPlaylist = true);
    try {
      final roads = await selection.plugin.queryChapterRoads(
        selection.item.src,
      );
      if (!mounted) return;
      if (roads.isEmpty) {
        KazumiDialog.showToast(
          message: '未能获取播放列表，请重试或选择其他结果',
          context: context,
        );
        return;
      }
      await openTvVideo(
        context,
        OnlineVideoPlaybackArgs(
          bangumiItem: _item,
          plugin: selection.plugin,
          title: selection.item.name,
          src: selection.item.src,
          roads: roads,
        ),
      );
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(
          message: '未能获取播放列表，请重试或选择其他结果',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPlaylist = false);
    }
  }

  Future<void> _openCollectPicker() async {
    final int current = _collectController.getCollectType(_item);
    final int? choice = await showDialog<int>(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogContext) =>
          _TvCollectStatusDialog(current: current),
    );
    if (!mounted || choice == null) return;
    try {
      if (choice == 0) {
        await _collectController.deleteCollect(_item);
      } else {
        await _collectController.addCollect(_item, type: choice);
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(
          message: '修改追番状态失败，请稍后重试',
          context: context,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Scaffold(
      backgroundColor: TvColors.background,
      body: Stack(
        children: [
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _handleScrollKey,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                m.sp(28),
                m.sp(14),
                m.sp(28),
                m.sp(32),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      TvPill(
                        onTap: () => Navigator.of(context).maybePop(),
                        padding: EdgeInsets.all(m.sp(10)),
                        child: Icon(Icons.arrow_back_rounded, size: m.sp(24)),
                      ),
                      SizedBox(width: m.sp(14)),
                      Expanded(
                        child: Text(
                          _title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: TvColors.text,
                            fontSize: m.sp(24),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: m.sp(18)),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(m.sp(14)),
                        child: SizedBox(
                          width: m.sp(200),
                          height: m.sp(200) / 0.65,
                          child: NetworkImgLayer(
                            src: _item.images['large'] ?? '',
                            width: m.sp(200),
                            height: m.sp(200) / 0.65,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      SizedBox(width: m.sp(24)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _title,
                              style: TextStyle(
                                color: TvColors.text,
                                fontSize: m.sp(30),
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            if (_item.name.trim().isNotEmpty &&
                                _item.name.trim() != _title) ...[
                              SizedBox(height: m.sp(6)),
                              Text(
                                _item.name,
                                style: TextStyle(
                                  color: TvColors.textSecondary,
                                  fontSize: m.sp(16),
                                ),
                              ),
                            ],
                            SizedBox(height: m.sp(12)),
                            Row(
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  color: Colors.amber,
                                  size: m.sp(22),
                                ),
                                SizedBox(width: m.sp(4)),
                                Text(
                                  _item.ratingScore > 0
                                      ? _item.ratingScore.toStringAsFixed(1)
                                      : '暂无评分',
                                  style: TextStyle(
                                    color: TvColors.text,
                                    fontSize: m.sp(19),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (_item.votes > 0) ...[
                                  SizedBox(width: m.sp(10)),
                                  Text(
                                    '${_item.votes} 人评分',
                                    style: TextStyle(
                                      color: TvColors.textSecondary,
                                      fontSize: m.sp(14),
                                    ),
                                  ),
                                ],
                                if (_item.rank > 0) ...[
                                  SizedBox(width: m.sp(16)),
                                  Text(
                                    '排名 #${_item.rank}',
                                    style: TextStyle(
                                      color: TvColors.textSecondary,
                                      fontSize: m.sp(14),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_item.airDate.trim().isNotEmpty) ...[
                              SizedBox(height: m.sp(8)),
                              Text(
                                '首播：${_item.airDate.trim()}',
                                style: TextStyle(
                                  color: TvColors.textSecondary,
                                  fontSize: m.sp(14),
                                ),
                              ),
                            ],
                            if (_item.tags.isNotEmpty) ...[
                              SizedBox(height: m.sp(12)),
                              Wrap(
                                spacing: m.sp(8),
                                runSpacing: m.sp(8),
                                children: [
                                  for (final BangumiTag tag
                                      in _item.tags.take(10))
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: m.sp(10),
                                        vertical: m.sp(5),
                                      ),
                                      decoration: BoxDecoration(
                                        color: TvColors.surfaceContainer,
                                        borderRadius:
                                            BorderRadius.circular(m.sp(10)),
                                      ),
                                      child: Text(
                                        tag.name,
                                        style: TextStyle(
                                          color: TvColors.textSecondary,
                                          fontSize: m.sp(13),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            SizedBox(height: m.sp(20)),
                            Row(
                              children: [
                                TvPill(
                                  selected: true,
                                  autofocus: true,
                                  onTap: _startWatching,
                                  borderRadius: m.sp(16),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: m.sp(24),
                                    vertical: m.sp(13),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.play_arrow_rounded,
                                        size: m.sp(24),
                                      ),
                                      SizedBox(width: m.sp(6)),
                                      Text(
                                        '开始观看',
                                        style: TextStyle(
                                          fontSize: m.sp(18),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: m.sp(14)),
                                Observer(
                                  builder: (context) {
                                    // 订阅收藏列表变化以刷新状态文案。
                                    _collectController.collectibles.length;
                                    final CollectType type =
                                        CollectType.fromValue(
                                      _collectController.getCollectType(_item),
                                    );
                                    return TvPill(
                                      onTap: _openCollectPicker,
                                      borderRadius: m.sp(16),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: m.sp(22),
                                        vertical: m.sp(13),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            type.isCollected
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            size: m.sp(20),
                                          ),
                                          SizedBox(width: m.sp(8)),
                                          Text(
                                            type.isCollected
                                                ? '追番状态：${type.label}'
                                                : '追番状态：未收藏',
                                            style: TextStyle(
                                              fontSize: m.sp(16),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: m.sp(26)),
                  Text(
                    '简介',
                    style: TextStyle(
                      color: TvColors.text,
                      fontSize: m.sp(20),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: m.sp(10)),
                  Text(
                    _item.summary.trim().isEmpty ? '暂无简介' : _item.summary.trim(),
                    style: TextStyle(
                      color: TvColors.textSecondary,
                      fontSize: m.sp(16),
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loadingPlaylist)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(32),
                      vertical: m.sp(24),
                    ),
                    decoration: BoxDecoration(
                      color: TvColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(m.sp(18)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: TvColors.primary),
                        SizedBox(height: m.sp(14)),
                        Text(
                          '正在获取播放列表…',
                          style: TextStyle(
                            color: TvColors.text,
                            fontSize: m.sp(16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TvCollectStatusDialog extends StatelessWidget {
  const _TvCollectStatusDialog({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    final types = CollectType.values.where((type) => type.isCollected).toList();
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(m.sp(48)),
      child: Container(
        constraints: BoxConstraints(maxWidth: m.sp(560)),
        padding: EdgeInsets.all(m.sp(28)),
        decoration: BoxDecoration(
          color: TvColors.surfaceContainer,
          borderRadius: BorderRadius.circular(m.sp(20)),
          border: Border.all(color: TvColors.text.withValues(alpha: 0.08)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '追番状态',
              style: TextStyle(
                color: TvColors.text,
                fontSize: m.sp(22),
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: m.sp(16)),
            Wrap(
              spacing: m.sp(10),
              runSpacing: m.sp(10),
              children: [
                for (final type in types)
                  TvPill(
                    selected: current == type.value,
                    autofocus: current == type.value || (current == 0 && type == types.first),
                    onTap: () => Navigator.of(context).pop(type.value),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(18),
                      vertical: m.sp(10),
                    ),
                    child: Text(
                      type.label,
                      style: TextStyle(fontSize: m.sp(16)),
                    ),
                  ),
                if (current != 0)
                  TvPill(
                    onTap: () => Navigator.of(context).pop(0),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(18),
                      vertical: m.sp(10),
                    ),
                    child: Text(
                      '取消追番',
                      style: TextStyle(fontSize: m.sp(16)),
                    ),
                  ),
              ],
            ),
            SizedBox(height: m.sp(18)),
            Align(
              alignment: Alignment.centerRight,
              child: TvPill(
                onTap: () => Navigator.of(context).pop(),
                padding: EdgeInsets.symmetric(
                  horizontal: m.sp(18),
                  vertical: m.sp(9),
                ),
                child: Text('关闭', style: TextStyle(fontSize: m.sp(15))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TvSourceDialog extends StatefulWidget {
  const _TvSourceDialog({
    required this.infoController,
    required this.pluginsController,
    required this.keyword,
    required this.searchService,
  });

  final InfoController infoController;
  final PluginsController pluginsController;
  final String keyword;
  final PluginSearchService searchService;

  @override
  State<_TvSourceDialog> createState() => _TvSourceDialogState();
}

class _TvSourceDialogState extends State<_TvSourceDialog> {
  final FocusNode _firstResultFocus = FocusNode(debugLabel: 'tv-source-first');
  final FocusNode _closeFocus = FocusNode(debugLabel: 'tv-source-close');
  bool _focusRequested = false;
  bool _closeFocusRequested = false;

  @override
  void dispose() {
    widget.searchService.cancel();
    _firstResultFocus.dispose();
    _closeFocus.dispose();
    super.dispose();
  }

  String _statusLabel(PluginSearchStatus status, int count) {
    switch (status) {
      case PluginSearchStatus.pending:
        return '搜索中…';
      case PluginSearchStatus.success:
        return '$count 个结果';
      case PluginSearchStatus.noResult:
        return '无结果';
      case PluginSearchStatus.captcha:
        return '需要验证，请换其他来源';
      case PluginSearchStatus.error:
        return '搜索失败';
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(m.sp(40)),
      child: Container(
        width: m.sp(980),
        height: MediaQuery.sizeOf(context).height * 0.82,
        padding: EdgeInsets.all(m.sp(26)),
        decoration: BoxDecoration(
          color: TvColors.background,
          borderRadius: BorderRadius.circular(m.sp(22)),
          border: Border.all(color: TvColors.text.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '选择播放源',
                        style: TextStyle(
                          color: TvColors.text,
                          fontSize: m.sp(24),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: m.sp(4)),
                      Text(
                        '关键词：${widget.keyword}',
                        style: TextStyle(
                          color: TvColors.textSecondary,
                          fontSize: m.sp(15),
                        ),
                      ),
                    ],
                  ),
                ),
                TvPill(
                  focusNode: _closeFocus,
                  onTap: () => Navigator.of(context).pop(),
                  padding: EdgeInsets.symmetric(
                    horizontal: m.sp(16),
                    vertical: m.sp(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.close_rounded, size: m.sp(19)),
                      SizedBox(width: m.sp(6)),
                      Text('关闭', style: TextStyle(fontSize: m.sp(15))),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: m.sp(14)),
            Expanded(
              child: Observer(
                builder: (context) {
                  final List<_SourceGroup> groups = [];
                  for (final plugin in widget.pluginsController.pluginList) {
                    final items = <SearchItem>[];
                    final seen = <String>{};
                    for (final response
                        in widget.infoController.pluginSearchResponseList) {
                      if (response.pluginName != plugin.name) continue;
                      for (final item in response.data) {
                        if (seen.add(item.src)) items.add(item);
                      }
                    }
                    final status = widget.infoController
                            .pluginSearchStatus[plugin.name] ??
                        PluginSearchStatus.pending;
                    groups.add(_SourceGroup(plugin, status, items));
                  }
                  final bool hasAnyItems =
                      groups.any((group) => group.items.isNotEmpty);
                  final bool allPending = groups.every(
                    (group) => group.status == PluginSearchStatus.pending,
                  );
                  if (hasAnyItems) {
                    if (!_focusRequested) {
                      _focusRequested = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _firstResultFocus.context != null) {
                          _firstResultFocus.requestFocus();
                        }
                      });
                    }
                  } else if (!_closeFocusRequested) {
                    _closeFocusRequested = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _closeFocus.context != null) {
                        _closeFocus.requestFocus();
                      }
                    });
                  }
                  if (groups.isEmpty) {
                    return Center(
                      child: Text(
                        '还没有安装规则，请先到「设置 → 规则管理」添加',
                        style: TextStyle(
                          color: TvColors.textSecondary,
                          fontSize: m.sp(16),
                        ),
                      ),
                    );
                  }
                  final List<Widget> children = [];
                  bool autofocusUsed = false;
                  for (final group in groups) {
                    children.add(
                      Padding(
                        padding: EdgeInsets.only(
                          top: m.sp(12),
                          bottom: m.sp(6),
                        ),
                        child: Row(
                          children: [
                            Text(
                              group.plugin.name,
                              style: TextStyle(
                                color: TvColors.text,
                                fontSize: m.sp(18),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: m.sp(10)),
                            Text(
                              _statusLabel(group.status, group.items.length),
                              style: TextStyle(
                                color: TvColors.textSecondary,
                                fontSize: m.sp(14),
                              ),
                            ),
                            if (group.status == PluginSearchStatus.pending)
                              Padding(
                                padding: EdgeInsets.only(left: m.sp(10)),
                                child: SizedBox(
                                  width: m.sp(16),
                                  height: m.sp(16),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: TvColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                    for (final item in group.items) {
                      final bool isFirst =
                          !autofocusUsed && group == _firstGroupWithItems(groups);
                      if (isFirst) autofocusUsed = true;
                      children.add(
                        Padding(
                          key: ValueKey('${group.plugin.name}::${item.src}'),
                          padding: EdgeInsets.only(bottom: m.sp(8)),
                          child: TvFocusable(
                            borderRadius: m.sp(12),
                            focusNode: isFirst ? _firstResultFocus : null,
                            onTap: () => Navigator.of(context).pop(
                              TvSourceSelection(
                                plugin: group.plugin,
                                item: item,
                              ),
                            ),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: m.sp(16),
                                vertical: m.sp(12),
                              ),
                              color: TvColors.surfaceContainerLow,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.play_circle_outline_rounded,
                                    color: TvColors.primary,
                                    size: m.sp(22),
                                  ),
                                  SizedBox(width: m.sp(10)),
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: TvColors.text,
                                        fontSize: m.sp(16),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                  }
                  if (allPending) {
                    children.add(
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: m.sp(20)),
                        child: Center(
                          child: Text(
                            '正在搜索所有播放源…',
                            style: TextStyle(
                              color: TvColors.textSecondary,
                              fontSize: m.sp(15),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView(
                    physics: const ClampingScrollPhysics(),
                    children: children,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  _SourceGroup? _firstGroupWithItems(List<_SourceGroup> groups) {
    for (final group in groups) {
      if (group.items.isNotEmpty) return group;
    }
    return null;
  }
}