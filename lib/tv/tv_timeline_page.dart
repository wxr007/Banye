import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/pages/timeline/timeline_controller.dart';
import 'package:banye/services/logging/logger.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端时间表：周一~周日切换 + 番组网格，对齐 KazumiTV 的 TimelineView。
class TvTimelinePage extends StatefulWidget {
  const TvTimelinePage({super.key});

  @override
  State<TvTimelinePage> createState() => _TvTimelinePageState();
}

class _TvTimelinePageState extends State<TvTimelinePage> {
  static const List<String> _weekdayLabels = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  late final TimelineController _controller;
  final FocusNode _firstCardFocus = FocusNode(debugLabel: 'tv-timeline-first');
  int _selectedDay = DateTime.now().weekday - 1;
  TimelineSort _sort = TimelineSort.popularity;

  @override
  void initState() {
    super.initState();
    _controller = inject<TimelineController>();
    if (_controller.snapshot == null && !_controller.isLoading) {
      unawaited(_controller.loadSeason(DateTime.now()));
    }
  }

  @override
  void dispose() {
    _firstCardFocus.dispose();
    super.dispose();
  }

  void _selectDay(int day) {
    if (day == _selectedDay) return;
    setState(() => _selectedDay = day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _firstCardFocus.context != null) {
        _firstCardFocus.requestFocus();
      }
    });
  }

  void _cycleSort() {
    final next = switch (_sort) {
      TimelineSort.popularity => TimelineSort.rating,
      TimelineSort.rating => TimelineSort.defaultOrder,
      TimelineSort.defaultOrder => TimelineSort.popularity,
    };
    setState(() => _sort = next);
    _controller.changeSort(next);
  }

  String get _sortLabel {
    return switch (_sort) {
      TimelineSort.popularity => '热度',
      TimelineSort.rating => '评分',
      TimelineSort.defaultOrder => '默认',
    };
  }

  Future<void> _retry() async {
    try {
      await _controller.loadSeason(DateTime.now(), force: true);
    } catch (error) {
      KazumiLogger().w('TvTimelinePage: retry failed', error: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Observer(
      builder: (context) {
        final bool loading = _controller.isLoading && _controller.snapshot == null;
        final bool failed = _controller.isTimeOut && _controller.snapshot == null;
        final watchingIds = _controller.loadWatchingBangumiIds();
        final collectedIds = _controller.loadCollectedBangumiIds();
        final calendar = _controller.filterCalendar(watchingIds);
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
                  for (var day = 0; day < 7; day++)
                    Padding(
                      padding: EdgeInsets.only(right: m.sp(8)),
                      child: TvPill(
                        selected: _selectedDay == day,
                        onTap: () => _selectDay(day),
                        padding: EdgeInsets.symmetric(
                          horizontal: m.sp(16),
                          vertical: m.sp(9),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _weekdayLabels[day],
                              style: TextStyle(
                                fontSize: m.sp(16),
                                fontWeight: _selectedDay == day
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: m.sp(6)),
                            Text(
                              '${calendar.length > day ? calendar[day].length : 0}',
                              style: TextStyle(
                                fontSize: m.sp(13),
                                color: TvColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Spacer(),
                  TvPill(
                    onTap: _cycleSort,
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(16),
                      vertical: m.sp(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sort_rounded, size: m.sp(19)),
                        SizedBox(width: m.sp(6)),
                        Text(
                          '排序：$_sortLabel',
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
              child: _buildBody(
                context,
                m,
                loading: loading,
                failed: failed,
                items: calendar.length > _selectedDay
                    ? calendar[_selectedDay]
                    : const <BangumiItem>[],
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
    required bool loading,
    required bool failed,
    required List<BangumiItem> items,
    required Set<int> collectedIds,
  }) {
    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: TvColors.primary),
      );
    }
    if (failed) {
      return TvMessageCard(
        icon: Icons.calendar_month_rounded,
        title: '时间表加载失败',
        subtitle: '请检查网络后按确定键重试',
        actionLabel: '重试',
        onTap: _retry,
      );
    }
    if (items.isEmpty) {
      return TvMessageCard(
        icon: Icons.event_busy_rounded,
        title: '${_weekdayLabels[_selectedDay]}暂时没有番组',
        subtitle: '可以切换到其他星期查看',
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
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            m.sp(8),
            horizontal,
            m.sp(28),
          ),
          physics: const ClampingScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: m.sp(18),
            crossAxisSpacing: spacing,
            mainAxisExtent: extent,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return TvBangumiCard(
              bangumiItem: item,
              isCollected: collectedIds.contains(item.id),
              autofocus: index == 0,
              focusNode: index == 0 ? _firstCardFocus : null,
              onTap: () => openTvInfo(context, item),
            );
          },
        );
      },
    );
  }
}