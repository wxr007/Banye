import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/bean/card/network_img_layer.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/modules/history/history_module.dart';
import 'package:banye/pages/history/history_controller.dart';
import 'package:banye/services/player/history_playback_service.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_navigation.dart';
import 'package:banye/tv/tv_theme.dart';

/// 电视端历史页：横版海报卡片网格，确定键继续播放，对齐 KazumiTV 的 HistoryView。
class TvHistoryPage extends StatefulWidget {
  const TvHistoryPage({super.key});

  @override
  State<TvHistoryPage> createState() => _TvHistoryPageState();
}

class _TvHistoryPageState extends State<TvHistoryPage> {
  late final HistoryController _controller;
  late final HistoryPlaybackService _playbackService;
  final FocusNode _firstCardFocus = FocusNode(debugLabel: 'tv-history-first');
  bool _opening = false;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _controller = inject<HistoryController>();
    _playbackService = inject<HistoryPlaybackService>();
    _controller.init();
  }

  @override
  void dispose() {
    _firstCardFocus.dispose();
    super.dispose();
  }

  Future<void> _play(History history) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final result = await _playbackService.open(history);
      if (!mounted) return;
      switch (result) {
        case HistoryPlaybackReady(:final args):
          await openTvVideo(context, args);
        case HistoryPlaybackUnavailable(:final reason):
          KazumiDialog.showToast(message: reason, context: context);
      }
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(
          message: '暂时无法继续播放，请稍后重试',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _clearAll() async {
    if (_clearing) return;
    final confirmed = await showTvConfirmDialog(
      context,
      title: '清空全部观看历史？',
      message: '此操作不可恢复。',
      confirmLabel: '清空',
    );
    if (!confirmed || !mounted) return;
    setState(() => _clearing = true);
    try {
      await _controller.clearAll();
      if (mounted) {
        setState(() {});
        KazumiDialog.showToast(message: '已清空观看历史', context: context);
      }
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(message: '清空观看历史失败', context: context);
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  String _timeLabel(DateTime time) {
    if (time.millisecondsSinceEpoch <= 0) return '';
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    if (diff.inDays < 30) return '${diff.inDays} 天前';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)}';
  }

  String _episodeLabel(History history) {
    if (history.lastWatchEpisodeName.isNotEmpty) {
      return history.lastWatchEpisodeName;
    }
    return '第 ${history.lastWatchEpisode} 话';
  }

  String _progressLabel(History history) {
    final progress = history.progresses[history.lastWatchEpisode]?.progress;
    if (progress == null || progress.inSeconds <= 0) return '';
    final seconds = (progress.inSeconds % 60).toString().padLeft(2, '0');
    final minutes = (progress.inMinutes % 60).toString().padLeft(2, '0');
    final position = progress.inHours > 0
        ? '${progress.inHours}:$minutes:$seconds'
        : '${progress.inMinutes}:$seconds';
    return '看到 $position';
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Stack(
      children: [
        Observer(
          builder: (context) {
            final List<History> items = _controller.histories.toList()
              ..sort(
                (a, b) => b.displayWatchTime.compareTo(a.displayWatchTime),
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
                      Text(
                        '共 ${items.length} 条记录',
                        style: TextStyle(
                          color: TvColors.textSecondary,
                          fontSize: m.sp(15),
                        ),
                      ),
                      const Spacer(),
                      if (items.isNotEmpty)
                        TvPill(
                          onTap: _clearAll,
                          padding: EdgeInsets.symmetric(
                            horizontal: m.sp(16),
                            vertical: m.sp(9),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.delete_outline_rounded,
                                  size: m.sp(19)),
                              SizedBox(width: m.sp(6)),
                              Text(
                                '清空历史',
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
                  child: _buildBody(context, m, items),
                ),
              ],
            );
          },
        ),
        if (_opening)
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
                        '正在获取播放信息…',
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
    );
  }

  Widget _buildBody(
    BuildContext context,
    TvMetrics m,
    List<History> items,
  ) {
    if (items.isEmpty) {
      return const TvMessageCard(
        icon: Icons.history_rounded,
        title: '还没有观看记录',
        subtitle: '看过的番剧会出现在这里',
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
            final history = items[index];
            return _TvHistoryCard(
              history: history,
              episodeLabel: _episodeLabel(history),
              progressLabel: _progressLabel(history),
              timeLabel: _timeLabel(history.displayWatchTime),
              autofocus: index == 0,
              focusNode: index == 0 ? _firstCardFocus : null,
              onTap: () => _play(history),
              metrics: m,
            );
          },
        );
      },
    );
  }
}

class _TvHistoryCard extends StatelessWidget {
  const _TvHistoryCard({
    required this.history,
    required this.episodeLabel,
    required this.progressLabel,
    required this.timeLabel,
    required this.autofocus,
    required this.onTap,
    required this.metrics,
    this.focusNode,
  });

  final History history;
  final String episodeLabel;
  final String progressLabel;
  final String timeLabel;
  final bool autofocus;
  final VoidCallback onTap;
  final FocusNode? focusNode;
  final TvMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final String title = history.bangumiItem.nameCn.trim().isEmpty
        ? history.bangumiItem.name
        : history.bangumiItem.nameCn;
    final String sourceLabel = HistoryEntryKind.normalize(history.entryKind) ==
            HistoryEntryKind.offline
        ? '缓存'
        : history.adapterName;
    return TvFocusable(
      autofocus: autofocus,
      focusNode: focusNode,
      onTap: onTap,
      borderRadius: m.sp(12),
      alignment: Alignment.topCenter,
      child: Container(
        color: TvColors.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double width = constraints.maxWidth;
                  final double height = constraints.maxHeight;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: TvColors.cardBackground,
                        child: NetworkImgLayer(
                          src: history.bangumiItem.images['large'] ?? '',
                          width: width,
                          height: height,
                          fit: BoxFit.cover,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.12),
                              Colors.black.withValues(alpha: 0.0),
                              Colors.black.withValues(alpha: 0.86),
                            ],
                            stops: const [0, 0.5, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: m.sp(10),
                        right: m.sp(10),
                        bottom: m.sp(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              episodeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: m.sp(13),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (progressLabel.isNotEmpty) ...[
                              SizedBox(height: m.sp(2)),
                              Text(
                                progressLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: TvColors.primary,
                                  fontSize: m.sp(11),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Positioned(
                        top: m.sp(8),
                        right: m.sp(8),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: m.sp(8),
                            vertical: m.sp(3),
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(m.sp(8)),
                          ),
                          child: Text(
                            sourceLabel,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: m.sp(11),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (timeLabel.isNotEmpty)
                        Positioned(
                          top: m.sp(8),
                          left: m.sp(8),
                          child: Text(
                            timeLabel,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: m.sp(11),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            SizedBox(
              height: m.sp(46),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: m.sp(8),
                  vertical: m.sp(5),
                ),
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: TvColors.text,
                    fontSize: m.sp(14),
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
