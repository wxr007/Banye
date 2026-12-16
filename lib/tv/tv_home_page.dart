import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/modules/collect/collect_type.dart';
import 'package:banye/pages/popular/popular_controller.dart';
import 'package:banye/repositories/collect_repository.dart';
import 'package:banye/services/logging/logger.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';
import 'package:banye/utils/constants.dart';

/// 电视端推荐页：热门/标签番组网格，对齐 KazumiTV 的 HomeView。
class TvHomePage extends StatefulWidget {
  const TvHomePage({super.key});

  @override
  State<TvHomePage> createState() => _TvHomePageState();
}

class _TvHomePageState extends State<TvHomePage> {
  late final PopularController _controller;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _controller = inject<PopularController>();
    _scrollController = ScrollController(
      initialScrollOffset: _controller.scrollOffset,
    );
    _scrollController.addListener(_onScroll);
    _loadInitial();
  }

  void _loadInitial() {
    if (_controller.currentTag.isEmpty) {
      if (_controller.trendList.isEmpty && !_controller.isLoadingMore) {
        unawaited(_controller.queryBangumiByTrend(type: 'init'));
      }
    } else if (_controller.bangumiList.isEmpty &&
        !_controller.isLoadingMore) {
      unawaited(_controller.queryBangumiByTag(type: 'init'));
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _controller.scrollOffset = position.pixels;
    if (position.pixels >= position.maxScrollExtent - 600 &&
        !_controller.isLoadingMore) {
      KazumiLogger().i('TvHomePage: load more bangumi');
      if (_controller.currentTag.isNotEmpty) {
        unawaited(_controller.queryBangumiByTag());
      } else {
        unawaited(_controller.queryBangumiByTrend());
      }
    }
  }

  Future<void> _openCategoryPicker() async {
    final selected = await showDialog<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _TvCategoryDialog(current: _controller.currentTag),
    );
    if (!mounted || selected == null) return;
    await _selectTag(selected);
  }

  Future<void> _selectTag(String tag) async {
    if (tag == _controller.currentTag) return;
    _controller.setCurrentTag(tag);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _controller.scrollOffset = 0;
    if (tag.isEmpty) {
      _controller.clearBangumiList();
      if (_controller.trendList.isEmpty) {
        await _controller.queryBangumiByTrend(type: 'init');
      }
    } else {
      await _controller.queryBangumiByTag(type: 'init');
    }
  }

  Future<void> _retry() async {
    if (_controller.currentTag.isEmpty) {
      await _controller.queryBangumiByTrend(type: 'init');
    } else {
      await _controller.queryBangumiByTag(type: 'init');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Observer(
      builder: (context) {
        final bool isTrend = _controller.currentTag.isEmpty;
        final List<BangumiItem> items = isTrend
            ? _controller.trendList.toList()
            : _controller.bangumiList.toList();
        final bool loading = _controller.isLoadingMore && items.isEmpty;
        final bool failed = _controller.isTimeOut && items.isEmpty;
        final Set<int> collectedIds = CollectRepository()
            .getBangumiIdsByTypes(
          CollectType.values.where((type) => type.isCollected).toList(),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                m.sp(28),
                m.sp(10),
                m.sp(28),
                m.sp(4),
              ),
              child: Row(
                children: [
                  TvPill(
                    onTap: _openCategoryPicker,
                    borderRadius: m.sp(16),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(14),
                      vertical: m.sp(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isTrend ? '热门番组' : _controller.currentTag,
                          style: TextStyle(
                            color: TvColors.text,
                            fontSize: m.sp(26),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: m.sp(10)),
                        Icon(
                          Icons.tune_rounded,
                          size: m.sp(22),
                          color: TvColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _buildBody(
                context,
                m,
                items: items,
                loading: loading,
                failed: failed,
                collectedIds: collectedIds,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    TvMetrics m, {
    required List<BangumiItem> items,
    required bool loading,
    required bool failed,
    required Set<int> collectedIds,
  }) {
    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: TvColors.primary),
      );
    }
    if (items.isEmpty) {
      return TvMessageCard(
        icon: failed
            ? Icons.wifi_tethering_error_rounded
            : Icons.live_tv_rounded,
        title: failed ? '加载失败' : '暂时没有加载到番组',
        subtitle: '请检查网络后按确定键重试',
        actionLabel: '重试',
        onTap: _retry,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final int columns = tvColumnCount(constraints.maxWidth);
        final double spacing = m.sp(14);
        final double horizontal = m.sp(28);
        final double cardWidth =
            (constraints.maxWidth - horizontal * 2 - spacing * (columns - 1)) /
                columns;
        final double titleHeight = m.sp(46);
        final double extent = cardWidth / 0.65 + titleHeight;
        return CustomScrollView(
          controller: _scrollController,
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                m.sp(8),
                horizontal,
                0,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: m.sp(18),
                  crossAxisSpacing: spacing,
                  mainAxisExtent: extent,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = items[index];
                    return TvBangumiCard(
                      bangumiItem: item,
                      isCollected: collectedIds.contains(item.id),
                      autofocus: index == 0,
                      onTap: () => openTvInfo(context, item),
                    );
                  },
                  childCount: items.length,
                ),
              ),
            ),
            if (_controller.isLoadingMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: m.sp(20)),
                  child: Center(
                    child: SizedBox(
                      width: m.sp(26),
                      height: m.sp(26),
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: TvColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: m.sp(28))),
          ],
        );
      },
    );
  }
}

class _TvCategoryDialog extends StatelessWidget {
  const _TvCategoryDialog({required this.current});

  final String current;

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    final List<String> tags = ['', ...defaultAnimeTags];
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(m.sp(48)),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: m.sp(920),
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        padding: EdgeInsets.all(m.sp(30)),
        decoration: BoxDecoration(
          color: TvColors.background,
          borderRadius: BorderRadius.circular(m.sp(24)),
          border: Border.all(color: TvColors.text.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.42),
              blurRadius: 24,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '番组标签',
              style: TextStyle(
                color: TvColors.text,
                fontSize: m.sp(26),
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: m.sp(20)),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: m.sp(12),
                  runSpacing: m.sp(12),
                  children: [
                    for (final tag in tags)
                      TvPill(
                        selected: tag == current,
                        autofocus: tag == current,
                        onTap: () => Navigator.of(context).pop(tag),
                        padding: EdgeInsets.symmetric(
                          horizontal: m.sp(20),
                          vertical: m.sp(12),
                        ),
                        child: Text(
                          tag.isEmpty ? '热门番组' : tag,
                          style: TextStyle(
                            fontSize: m.sp(17),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
}