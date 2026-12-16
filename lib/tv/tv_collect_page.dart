import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/modules/collect/collect_module.dart';
import 'package:banye/modules/collect/collect_type.dart';
import 'package:banye/pages/collect/collect_controller.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端追番页：全部 + 各收藏状态筛选 + 番组网格，对齐 KazumiTV 的 CollectView。
class TvCollectPage extends StatefulWidget {
  const TvCollectPage({super.key});

  @override
  State<TvCollectPage> createState() => _TvCollectPageState();
}

class _TvCollectPageState extends State<TvCollectPage> {
  static const List<int> _filterValues = [0, 1, 2, 3, 4, 5];

  late final CollectController _controller;
  final FocusNode _firstCardFocus = FocusNode(debugLabel: 'tv-collect-first');
  int _filterIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = inject<CollectController>();
    _controller.loadCollectibles();
  }

  @override
  void dispose() {
    _firstCardFocus.dispose();
    super.dispose();
  }

  String _filterLabel(int value) {
    if (value == 0) return '全部';
    return CollectType.fromValue(value).label;
  }

  void _selectFilter(int index) {
    if (index == _filterIndex) return;
    setState(() => _filterIndex = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _firstCardFocus.context != null) {
        _firstCardFocus.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Observer(
      builder: (context) {
        final int filterValue = _filterValues[_filterIndex];
        final List<CollectedBangumi> items = _controller.collectibles
            .where((item) => filterValue == 0 || item.type == filterValue)
            .toList()
          ..sort((a, b) => b.time.compareTo(a.time));
        final int total = _controller.collectibles.length;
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
                  for (var i = 0; i < _filterValues.length; i++)
                    Padding(
                      padding: EdgeInsets.only(right: m.sp(8)),
                      child: TvPill(
                        selected: _filterIndex == i,
                        onTap: () => _selectFilter(i),
                        padding: EdgeInsets.symmetric(
                          horizontal: m.sp(16),
                          vertical: m.sp(9),
                        ),
                        child: Text(
                          _filterLabel(_filterValues[i]),
                          style: TextStyle(
                            fontSize: m.sp(16),
                            fontWeight: _filterIndex == i
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    '共 $total 部',
                    style: TextStyle(
                      color: TvColors.textSecondary,
                      fontSize: m.sp(15),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _buildBody(context, m, items),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    TvMetrics m,
    List<CollectedBangumi> items,
  ) {
    if (items.isEmpty) {
      return const TvMessageCard(
        icon: Icons.favorite_border_rounded,
        title: '还没有追番',
        subtitle: '在番剧详情页按「追番状态」把喜欢的番剧加入这里',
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
              bangumiItem: item.bangumiItem,
              isCollected: true,
              autofocus: index == 0,
              focusNode: index == 0 ? _firstCardFocus : null,
              onTap: () => openTvInfo(context, item.bangumiItem),
            );
          },
        );
      },
    );
  }
}