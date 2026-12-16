import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/modules/search/search_history_module.dart';
import 'package:banye/pages/search/search_controller.dart';
import 'package:banye/repositories/collect_repository.dart';
import 'package:banye/repositories/search_history_repository.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端搜索页：搜索框（确定键呼出系统输入法）+ 最近搜索 + 结果网格，
/// 对齐 KazumiTV 的 SearchView。
class TvSearchPage extends StatefulWidget {
  const TvSearchPage({super.key});

  @override
  State<TvSearchPage> createState() => _TvSearchPageState();
}

class _TvSearchPageState extends State<TvSearchPage> {
  late final SearchPageController _controller;
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocus = FocusNode(debugLabel: 'tv-search-input');
  final ScrollController _scrollController = ScrollController();
  String _activeQuery = '';

  @override
  void initState() {
    super.initState();
    _controller = SearchPageController(
      inject<ICollectRepository>(),
      inject<ISearchHistoryRepository>(),
    );
    _controller.loadSearchHistories();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 500 &&
        _activeQuery.isNotEmpty &&
        !_controller.isLoading &&
        _controller.hasMoreSearchResults) {
      unawaited(_controller.searchBangumi(_activeQuery));
    }
  }

  Future<void> _search([String? value]) async {
    final String query = (value ?? _inputController.text).trim();
    if (query.isEmpty) return;
    if (_inputController.text != query) {
      _inputController.text = query;
      _inputController.selection =
          TextSelection.collapsed(offset: query.length);
    }
    setState(() => _activeQuery = query);
    await _controller.searchBangumi(query, type: 'init');
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Scaffold(
      backgroundColor: TvColors.background,
      body: SafeArea(
        child: Observer(
          builder: (context) {
            final bool hasInput = _inputController.text.trim().isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    m.sp(24),
                    m.sp(14),
                    m.sp(24),
                    m.sp(10),
                  ),
                  child: Row(
                    children: [
                      TvPill(
                        onTap: () => Navigator.of(context).maybePop(),
                        padding: EdgeInsets.all(m.sp(10)),
                        child: Icon(Icons.arrow_back_rounded,
                            size: m.sp(24)),
                      ),
                      SizedBox(width: m.sp(12)),
                      Expanded(
                        child: Container(
                          height: m.sp(56),
                          padding:
                              EdgeInsets.symmetric(horizontal: m.sp(16)),
                          decoration: BoxDecoration(
                            color: TvColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(m.sp(14)),
                            border: Border.all(
                              color: TvColors.text.withValues(alpha: 0.10),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: TextField(
                            controller: _inputController,
                            focusNode: _inputFocus,
                            autofocus: true,
                            style: TextStyle(
                              color: TvColors.text,
                              fontSize: m.sp(20),
                            ),
                            cursorColor: TvColors.primary,
                            textInputAction: TextInputAction.search,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (value) => _search(value),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: '搜索番剧，按确定键输入关键词',
                              hintStyle: TextStyle(
                                color: TvColors.textSecondary
                                    .withValues(alpha: 0.62),
                                fontSize: m.sp(18),
                              ),
                              icon: Icon(
                                Icons.search_rounded,
                                color: TvColors.textSecondary,
                                size: m.sp(24),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: m.sp(10)),
                      if (hasInput)
                        Padding(
                          padding: EdgeInsets.only(right: m.sp(8)),
                          child: TvPill(
                            onTap: () {
                              _inputController.clear();
                              setState(() {});
                              _inputFocus.requestFocus();
                            },
                            padding: EdgeInsets.symmetric(
                              horizontal: m.sp(16),
                              vertical: m.sp(12),
                            ),
                            child: Text(
                              '清除',
                              style: TextStyle(fontSize: m.sp(16)),
                            ),
                          ),
                        ),
                      TvPill(
                        selected: true,
                        onTap: _search,
                        padding: EdgeInsets.symmetric(
                          horizontal: m.sp(20),
                          vertical: m.sp(12),
                        ),
                        child: Text(
                          '搜索',
                          style: TextStyle(
                            fontSize: m.sp(16),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: hasInput
                      ? _buildResults(context, m)
                      : _buildRecentSearches(context, m),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRecentSearches(BuildContext context, TvMetrics m) {
    final List<SearchHistory> histories =
        _controller.searchHistories.take(12).toList();
    if (histories.isEmpty) {
      return TvMessageCard(
        icon: Icons.magnifyingglass_rounded,
        title: '搜索番剧',
        subtitle: '输入关键词搜索你喜欢的番剧',
        autofocus: false,
      );
    }
    return Align(
      alignment: Alignment.topLeft,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: m.sp(28)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '最近搜索',
                  style: TextStyle(
                    color: TvColors.text,
                    fontSize: m.sp(18),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TvPill(
                  onTap: () => _controller.clearSearchHistory(),
                  padding: EdgeInsets.symmetric(
                    horizontal: m.sp(14),
                    vertical: m.sp(7),
                  ),
                  child: Text(
                    '清除',
                    style: TextStyle(fontSize: m.sp(14)),
                  ),
                ),
              ],
            ),
            SizedBox(height: m.sp(12)),
            Wrap(
              spacing: m.sp(12),
              runSpacing: m.sp(12),
              children: [
                for (final history in histories)
                  TvPill(
                    onTap: () {
                      _inputController.text = history.keyword;
                      _search(history.keyword);
                    },
                    borderRadius: m.sp(14),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(16),
                      vertical: m.sp(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_rounded, size: m.sp(17)),
                        SizedBox(width: m.sp(8)),
                        Text(
                          history.keyword,
                          style: TextStyle(
                            color: TvColors.text,
                            fontSize: m.sp(16),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(BuildContext context, TvMetrics m) {
    final bool loading = _controller.isLoading;
    final bool authError = _controller.searchAuthError != null;
    final List<BangumiItem> results = _controller.bangumiList.toList();
    if (loading && results.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: TvColors.primary),
            SizedBox(height: m.sp(12)),
            Text(
              '搜索中…',
              style: TextStyle(
                color: TvColors.textSecondary,
                fontSize: m.sp(16),
              ),
            ),
          ],
        ),
      );
    }
    if (results.isEmpty) {
      return TvMessageCard(
        icon: Icons.search_off_rounded,
        title: authError ? '搜索受限' : '未找到结果',
        subtitle: authError ? '请检查 Bangumi 授权设置，或换个关键词重试' : '按返回键修改关键词再试试',
        autofocus: false,
      );
    }
    final Set<int> collectedIds = _controller.loadCollectedBangumiIds();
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
                m.sp(6),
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
                    final item = results[index];
                    return TvBangumiCard(
                      bangumiItem: item,
                      isCollected: collectedIds.contains(item.id),
                      onTap: () => openTvInfo(context, item),
                    );
                  },
                  childCount: results.length,
                ),
              ),
            ),
            if (loading && results.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: m.sp(18)),
                  child: Center(
                    child: SizedBox(
                      width: m.sp(24),
                      height: m.sp(24),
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