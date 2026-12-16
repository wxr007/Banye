import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/tv/tv_collect_page.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_history_page.dart';
import 'package:banye/tv/tv_home_page.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';
import 'package:banye/tv/tv_timeline_page.dart';

/// 电视端主壳：顶部导航（搜索 / 推荐 / 时间表 / 追番 / 历史 / 设置）+ 内容区，
/// 布局对齐 KazumiTV 的 MainTabView。
class TvShell extends StatefulWidget {
  const TvShell({super.key});

  @override
  State<TvShell> createState() => _TvShellState();
}

class _TvTab {
  const _TvTab(this.title, this.icon);

  final String title;
  final IconData icon;
}

const List<_TvTab> _tabs = [
  _TvTab('推荐', Icons.home_rounded),
  _TvTab('时间表', Icons.calendar_month_rounded),
  _TvTab('追番', Icons.favorite_rounded),
  _TvTab('历史', Icons.history_rounded),
];

class _TvShellState extends State<TvShell> {
  int _tabIndex = 0;
  DateTime? _lastExitPromptAt;

  void _selectTab(int index) {
    if (index == _tabIndex) return;
    _lastExitPromptAt = null;
    setState(() => _tabIndex = index);
  }

  void _handleBack() {
    if (_tabIndex != 0) {
      setState(() => _tabIndex = 0);
      return;
    }
    final now = DateTime.now();
    final last = _lastExitPromptAt;
    if (last == null || now.difference(last) > const Duration(seconds: 2)) {
      _lastExitPromptAt = now;
      KazumiDialog.showToast(message: '再按一次退出应用', context: context);
      return;
    }
    _lastExitPromptAt = null;
    SystemNavigator.pop();
  }

  Widget _buildTabBody() {
    switch (_tabIndex) {
      case 0:
        return const TvHomePage();
      case 1:
        return const TvTimelinePage();
      case 2:
        return const TvCollectPage();
      case 3:
        return const TvHistoryPage();
      default:
        return const TvHomePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    final double navHeight = m.sp(72);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: TvColors.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(top: navHeight),
                child: _buildTabBody(),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: navHeight,
                padding: EdgeInsets.symmetric(horizontal: m.sp(22)),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      TvColors.background.withValues(alpha: 0.98),
                      TvColors.background.withValues(alpha: 0.86),
                      TvColors.background.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    TvPill(
                      onTap: () => openTvSearch(context),
                      padding: EdgeInsets.all(m.sp(11)),
                      child: Icon(Icons.search_rounded, size: m.sp(26)),
                    ),
                    SizedBox(width: m.sp(10)),
                    for (var i = 0; i < _tabs.length; i++)
                      Padding(
                        padding: EdgeInsets.only(right: m.sp(8)),
                        child: TvPill(
                          selected: _tabIndex == i,
                          onTap: () => _selectTab(i),
                          padding: EdgeInsets.symmetric(
                            horizontal: m.sp(18),
                            vertical: m.sp(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_tabs[i].icon, size: m.sp(21)),
                              SizedBox(width: m.sp(8)),
                              Text(
                                _tabs[i].title,
                                style: TextStyle(
                                  fontSize: m.sp(17),
                                  fontWeight: _tabIndex == i
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                    TvPill(
                      onTap: () => openTvSettings(context),
                      padding: EdgeInsets.symmetric(
                        horizontal: m.sp(18),
                        vertical: m.sp(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.settings_rounded, size: m.sp(21)),
                          SizedBox(width: m.sp(8)),
                          Text(
                            '设置',
                            style: TextStyle(
                              fontSize: m.sp(17),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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