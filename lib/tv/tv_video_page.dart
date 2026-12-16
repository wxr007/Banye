import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:canvas_danmaku/models/danmaku_content_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/modules/danmaku/danmaku_module.dart';
import 'package:banye/pages/download/download_controller.dart';
import 'package:banye/pages/history/history_controller.dart';
import 'package:banye/pages/my/my_controller.dart';
import 'package:banye/pages/player/player_controller.dart';
import 'package:banye/pages/player/player_item_surface.dart';
import 'package:banye/pages/video/video_controller.dart';
import 'package:banye/pages/video/video_playback_args.dart';
import 'package:banye/repositories/download_repository.dart';
import 'package:banye/services/download/download_manager.dart';
import 'package:banye/services/logging/logger.dart';
import 'package:banye/services/player/audio_controller.dart';
import 'package:banye/services/shaders/shader_asset_service.dart';
import 'package:banye/services/storage/storage.dart';
import 'package:banye/tv/tv_focusable.dart';
import 'package:banye/tv/tv_theme.dart';
import 'package:banye/utils/constants.dart';

enum _TvPlayerControl {
  progress,
  prev,
  rewind,
  playPause,
  forward,
  next,
  danmaku,
  playlist,
}

const List<_TvPlayerControl> _bottomControls = [
  _TvPlayerControl.prev,
  _TvPlayerControl.rewind,
  _TvPlayerControl.playPause,
  _TvPlayerControl.forward,
  _TvPlayerControl.next,
  _TvPlayerControl.danmaku,
  _TvPlayerControl.playlist,
];

enum _PlaylistFocusKind { close, road, episode }

/// 电视端播放器：复用手机端的解析与播放控制器，界面与控制逻辑参考 KazumiTV PlayerView。
///
/// 遥控器逻辑：
/// - 隐藏控件时：左右键快退/快进，上下键或确定键呼出控件，播放/暂停键切换播放状态
/// - 显示控件时：方向键在进度条与底部按钮间移动，进度条上左右键快进/快退，确定键激活
/// - 返回键：先收起选集面板，再收起控件，最后退出播放页
class TvVideoPage extends StatefulWidget {
  const TvVideoPage({super.key, required this.args});

  final VideoPlaybackArgs args;

  @override
  State<TvVideoPage> createState() => _TvVideoPageState();
}

class _TvVideoPageState extends State<TvVideoPage> {
  late final GlobalKey _keyboardKey = GlobalKey();
  late final FocusNode _keyboardFocus;
  late final HistoryController _historyController;
  late final VideoPageController _videoPageController;
  late final PlayerController _playerController;
  late final MyController _myController;

  // 播放设置。
  late bool _playResume;
  late bool _autoPlayNext;
  late int _arrowSkipTime;

  // 弹幕设置。
  late double _danmakuFontSize;
  late bool _danmakuBorder;
  late double _opacity;
  late double _danmakuArea;
  late bool _hideTop;
  late bool _hideBottom;
  late bool _hideScroll;
  late bool _massiveMode;
  late bool _danmakuColor;
  late bool _danmakuBiliBiliSource;
  late bool _danmakuGamerSource;
  late bool _danmakuDanDanSource;
  late double _danmakuDuration;
  late double _danmakuLineHeight;
  late int _danmakuFontWeight;
  late bool _danmakuUseSystemFont;
  late double _danmakuBorderSize;

  // 控件与选集焦点状态。
  bool _showControls = true;
  _TvPlayerControl _focusedControl = _TvPlayerControl.progress;
  _TvPlayerControl _lastBottomControl = _TvPlayerControl.playPause;
  Timer? _hideControlsTimer;
  Timer? _tickTimer;
  Timer? _seekFeedbackTimer;
  String? _seekFeedbackText;

  bool _showPlaylist = false;
  _PlaylistFocusKind _playlistFocusKind = _PlaylistFocusKind.episode;
  int _playlistFocusIndex = 0;
  int _playlistRoad = 0;
  int _playlistColumns = 4;
  final ScrollController _playlistScrollController = ScrollController();

  // 弹幕状态。
  bool _danmakuCanvasReady = false;
  late Duration _lastDanmakuPosition;
  StreamSubscription<Duration>? _danmakuPositionSubscription;
  static const Duration _maxPlaybackStep = Duration(milliseconds: 1500);

  @override
  void initState() {
    super.initState();
    _keyboardFocus = FocusNode(debugLabel: 'TvVideoPage');
    _historyController = inject<HistoryController>();
    _myController = inject<MyController>();
    _videoPageController = VideoPageController(
      _historyController,
      inject<IDownloadRepository>(),
      inject<IDownloadManager>(),
    );
    _playerController = PlayerController(
      inject<ShaderAssetService>(),
      inject<DownloadController>(),
      inject<AudioController>(),
    );

    _playResume = GStorage.getSetting(SettingsKeys.playResume);
    _autoPlayNext = GStorage.getSetting(SettingsKeys.autoPlayNext);
    _arrowSkipTime = GStorage.getSetting(SettingsKeys.arrowKeySkipTime);
    if (_arrowSkipTime <= 0) _arrowSkipTime = 10;

    _danmakuFontSize = GStorage.getSetting(SettingsKeys.danmakuFontSize);
    _danmakuBorder = GStorage.getSetting(SettingsKeys.danmakuBorder);
    _opacity = GStorage.getSetting(SettingsKeys.danmakuOpacity);
    _danmakuArea = GStorage.getSetting(SettingsKeys.danmakuArea);
    _hideTop = !GStorage.getSetting(SettingsKeys.danmakuTop);
    _hideBottom = !GStorage.getSetting(SettingsKeys.danmakuBottom);
    _hideScroll = !GStorage.getSetting(SettingsKeys.danmakuScroll);
    _massiveMode = GStorage.getSetting(SettingsKeys.danmakuMassive);
    _danmakuColor = GStorage.getSetting(SettingsKeys.danmakuColor);
    _danmakuDuration = GStorage.getSetting(SettingsKeys.danmakuDuration);
    _danmakuLineHeight = GStorage.getSetting(SettingsKeys.danmakuLineHeight);
    _danmakuBiliBiliSource =
        GStorage.getSetting(SettingsKeys.danmakuBiliBiliSource);
    _danmakuGamerSource = GStorage.getSetting(SettingsKeys.danmakuGamerSource);
    _danmakuDanDanSource =
        GStorage.getSetting(SettingsKeys.danmakuDanDanSource);
    _danmakuFontWeight = GStorage.getSetting(SettingsKeys.danmakuFontWeight);
    _danmakuUseSystemFont = GStorage.getSetting(SettingsKeys.useSystemFont);
    _danmakuBorderSize = GStorage.getSetting(SettingsKeys.danmakuBorderSize);

    _playerController.danmaku.setDanmakuEnabled(
      GStorage.getSetting(SettingsKeys.danmakuEnabledByDefault),
    );
    _videoPageController.applyPlaybackArgs(widget.args);
    _lastDanmakuPosition = _playerController.playback.playerPosition;
    _danmakuPositionSubscription =
        _playerController.playback.positionStream.listen(
      _emitDanmakusPlayedTo,
    );
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());

    if (Platform.isAndroid) {
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } catch (_) {}
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializePlayback();
    });
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _tickTimer?.cancel();
    _danmakuPositionSubscription?.cancel();
    _playlistScrollController.dispose();
    _keyboardFocus.dispose();
    final identity = _videoPageController.currentHistoryIdentity;
    if (identity != null && identity.canRecord) {
      unawaited(
        _historyController.updateHistory(
          identity,
          _playerController.playback.playerPosition,
          duration: _playerController.playback.playerDuration,
        ),
      );
    }
    _playerController.beginShutdown();
    _videoPageController.dispose();
    if (Platform.isAndroid) {
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setSystemUIOverlayStyle(
          const SystemUiOverlayStyle(
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarColor: Colors.transparent,
          ),
        );
      } catch (_) {}
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // 播放初始化与控制
  // ---------------------------------------------------------------------------

  void _initializePlayback() {
    if (!mounted) return;
    final vpc = _videoPageController;
    if (vpc.isOfflineMode) {
      final identity = vpc.currentHistoryIdentity;
      final offset = identity == null ? 0 : vpc.getHistoryOffsetFor(identity);
      final selection = vpc.selectedEpisode;
      unawaited(
        _changeEpisode(selection.episode, road: selection.road, offset: offset),
      );
      return;
    }
    int offset = 0;
    if (!vpc.episodePinned) {
      final progress = _historyController.lastWatching(
        vpc.bangumiItem,
        vpc.currentPlugin.name,
      );
      if (progress != null &&
          progress.road >= 0 &&
          progress.road < vpc.roadList.length) {
        final roadData = vpc.roadList[progress.road];
        if (progress.episode > 0 && progress.episode <= roadData.data.length) {
          vpc.resetEpisodeState(episode: progress.episode, road: progress.road);
          if (_playResume) offset = progress.progress.inSeconds;
        }
      }
    }
    final selection = vpc.selectedEpisode;
    unawaited(
      _changeEpisode(selection.episode, road: selection.road, offset: offset),
    );
  }

  Future<void> _changeEpisode(
    int episode, {
    int road = 0,
    int offset = 0,
  }) async {
    if (!mounted) return;
    try {
      await _videoPageController.changeEpisode(
        episode,
        currentRoad: road,
        offset: offset,
        playerController: _playerController,
      );
    } catch (error) {
      KazumiLogger().w('TvVideoPage: change episode failed', error: error);
    }
    if (mounted) {
      _scheduleHideControls();
    }
  }

  void _onTick() {
    if (!mounted) return;
    final playback = _playerController.playback;
    _playerController.syncPlaybackState();
    final identity = _videoPageController.currentHistoryIdentity;
    if (playback.playerPlaying &&
        !_videoPageController.loading &&
        identity != null &&
        identity.canRecord) {
      unawaited(
        _historyController.updateHistory(
          identity,
          playback.playerPosition,
          duration: playback.playerDuration,
        ),
      );
    }
    if (playback.completed && !_videoPageController.loading) {
      if (playback.resumedNearEnd) {
        unawaited(playback.restartFromBeginning());
      } else if (_autoPlayNext) {
        final selection = _videoPageController.playbackEpisode;
        if (selection.road >= 0 &&
            selection.road < _videoPageController.roadList.length) {
          final int length =
              _videoPageController.roadList[selection.road].data.length;
          if (selection.episode < length) {
            unawaited(
              _changeEpisode(selection.episode + 1, road: selection.road),
            );
          }
        }
      }
    }
  }

  Future<void> _togglePlayPause() async {
    await _playerController.playOrPause();
    if (!mounted) return;
    setState(() {});
    _scheduleHideControls();
  }

  Future<void> _seekBySeconds(int seconds) async {
    if (seconds == 0) return;
    try {
      await _playerController.seekBy(Duration(seconds: seconds));
    } catch (error) {
      KazumiLogger().w('TvVideoPage: seek failed', error: error);
    }
    if (!mounted) return;
    setState(() {
      _seekFeedbackText =
          seconds > 0 ? '快进 ${seconds.abs()} 秒' : '快退 ${seconds.abs()} 秒';
    });
    _seekFeedbackTimer?.cancel();
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _seekFeedbackText = null);
    });
    _scheduleHideControls();
  }

  Future<void> _playAdjacent(int direction) async {
    if (_videoPageController.loading) return;
    final selection = _videoPageController.selectedEpisode;
    final int road = selection.road;
    if (road < 0 || road >= _videoPageController.roadList.length) return;
    final int length = _videoPageController.roadList[road].data.length;
    final int target = selection.episode + direction;
    if (target > length) {
      KazumiDialog.showToast(message: '已经是最新一集', context: context);
      return;
    }
    if (target <= 0) {
      KazumiDialog.showToast(message: '已经是第一集', context: context);
      return;
    }
    final ref = _videoPageController.resolveEpisode(
      VideoEpisodeSelection(episode: target, road: road),
    );
    if (ref != null) {
      KazumiDialog.showToast(message: '正在加载${ref.displayTitle}', context: context);
    }
    await _changeEpisode(target, road: road);
  }

  void _retryCurrentEpisode() {
    final selection = _videoPageController.selectedEpisode;
    setState(() => _showControls = true);
    unawaited(_changeEpisode(selection.episode, road: selection.road));
  }

  void _toggleDanmaku() {
    final danmaku = _playerController.danmaku;
    if (_danmakuCanvasReady) {
      danmaku.canvasController.clear();
    }
    if (danmaku.danmakuOn) {
      danmaku.setDanmakuEnabled(false);
      unawaited(
        GStorage.putSetting(SettingsKeys.danmakuEnabledByDefault, false),
      );
      return;
    }
    if (danmaku.danDanmakus.isEmpty) {
      KazumiDialog.showToast(message: '暂无弹幕', context: context);
      return;
    }
    danmaku.setDanmakuEnabled(true);
    unawaited(
      GStorage.putSetting(SettingsKeys.danmakuEnabledByDefault, true),
    );
  }

  // ---------------------------------------------------------------------------
  // 弹幕
  // ---------------------------------------------------------------------------

  bool _isDanmakuSourceEnabled(DanmakuEntry danmaku) {
    if (!_danmakuBiliBiliSource && danmaku.source.contains('BiliBili')) {
      return false;
    }
    if (!_danmakuGamerSource && danmaku.source.contains('Gamer')) {
      return false;
    }
    if (!_danmakuDanDanSource &&
        !(danmaku.source.contains('BiliBili') ||
            danmaku.source.contains('Gamer'))) {
      return false;
    }
    return true;
  }

  DanmakuItemType _danmakuItemType(DanmakuEntry danmaku) {
    if (danmaku.type == 4) return DanmakuItemType.bottom;
    if (danmaku.type == 5) return DanmakuItemType.top;
    return DanmakuItemType.scroll;
  }

  void _emitDanmakusPlayedTo(Duration position) {
    if (!_danmakuCanvasReady) {
      _lastDanmakuPosition = position;
      return;
    }
    final previous = _lastDanmakuPosition;
    final step = position - previous;
    final playback = _playerController.playback;
    if (step.abs() > _maxPlaybackStep * playback.playerSpeed) {
      _lastDanmakuPosition = position;
      _playerController.danmaku.canvasController.clear();
      return;
    }
    if (step <= Duration.zero) return;
    _lastDanmakuPosition = position;
    if (!playback.playerPlaying ||
        playback.playerBuffering ||
        !_playerController.danmaku.danmakuOn) {
      return;
    }
    for (final danmaku
        in _playerController.danmaku.danmakusPlayedBetween(previous, position)) {
      if (!_isDanmakuSourceEnabled(danmaku) ||
          _myController.isDanmakuBlocked(danmaku.message)) {
        continue;
      }
      _playerController.danmaku.canvasController.addDanmaku(
        DanmakuContentItem(
          danmaku.message,
          color: _danmakuColor ? danmaku.color : Colors.white,
          type: _danmakuItemType(danmaku),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 遥控器按键处理
  // ---------------------------------------------------------------------------

  bool _isArrow(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
  }

  bool _isPlayPauseKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.mediaPlayPause ||
        key == LogicalKeyboardKey.mediaPlay ||
        key == LogicalKeyboardKey.mediaPause;
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final bool isDown = event is KeyDownEvent;
    final bool isRepeat = event is KeyRepeatEvent;
    final bool activate = isTvActivateKey(key);
    final bool playPauseKey = _isPlayPauseKey(key);
    final bool error = _videoPageController.errorMessage != null;

    if (error) {
      if (isDown && (activate || playPauseKey)) {
        _retryCurrentEpisode();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (_showPlaylist) {
      if (activate) {
        if (isDown) _performPlaylistSelection();
        return KeyEventResult.handled;
      }
      if (_isArrow(key)) {
        if (isDown || isRepeat) _handlePlaylistArrow(key);
        return KeyEventResult.handled;
      }
      if (playPauseKey) {
        if (isDown) {
          unawaited(_togglePlayPause());
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (playPauseKey) {
      if (isDown) {
        _showControlsOverlay();
        unawaited(_togglePlayPause());
      }
      return KeyEventResult.handled;
    }

    if (_showControls) {
      if (activate) {
        if (isDown) _activateFocusedControl();
        return KeyEventResult.handled;
      }
      if (_isArrow(key)) {
        if (isDown || isRepeat) _handleControlsArrow(key);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // 控件隐藏状态
    if (activate ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      if (isDown) _showControlsOverlay();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (isDown || isRepeat) unawaited(_seekBySeconds(-_arrowSkipTime));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (isDown || isRepeat) unawaited(_seekBySeconds(_arrowSkipTime));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _showControlsOverlay({bool autoHide = true}) {
    if (!mounted) return;
    setState(() {
      _showControls = true;
    });
    _hideControlsTimer?.cancel();
    if (autoHide) _scheduleHideControls();
  }

  void _hideControls() {
    _hideControlsTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _showControls = false;
    });
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    if (!mounted) return;
    if (!_showControls || _showPlaylist) return;
    if (!_playerController.playback.playing) return;
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() {
        _showControls = false;
      });
    });
  }

  void _handleBackPressed() {
    if (_showPlaylist) {
      _closePlaylist();
      return;
    }
    if (_showControls) {
      _hideControls();
    }
  }

  void _handleControlsArrow(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (_focusedControl == _TvPlayerControl.progress) {
        unawaited(_seekBySeconds(-_arrowSkipTime));
      } else {
        _moveBottomFocus(-1);
      }
    } else if (key == LogicalKeyboardKey.arrowRight) {
      if (_focusedControl == _TvPlayerControl.progress) {
        unawaited(_seekBySeconds(_arrowSkipTime));
      } else {
        _moveBottomFocus(1);
      }
    } else if (key == LogicalKeyboardKey.arrowUp) {
      if (_focusedControl != _TvPlayerControl.progress) {
        setState(() => _focusedControl = _TvPlayerControl.progress);
      }
    } else if (key == LogicalKeyboardKey.arrowDown) {
      if (_focusedControl == _TvPlayerControl.progress) {
        setState(() => _focusedControl = _lastBottomControl);
      }
    }
    _scheduleHideControls();
  }

  void _moveBottomFocus(int delta) {
    final int current = _bottomControls.indexOf(_focusedControl);
    if (current < 0) {
      setState(() => _focusedControl = _lastBottomControl);
      return;
    }
    final int next = (current + delta).clamp(0, _bottomControls.length - 1);
    final control = _bottomControls[next];
    setState(() {
      _focusedControl = control;
      _lastBottomControl = control;
    });
  }

  void _activateFocusedControl() {
    switch (_focusedControl) {
      case _TvPlayerControl.progress:
      case _TvPlayerControl.playPause:
        unawaited(_togglePlayPause());
        break;
      case _TvPlayerControl.prev:
        unawaited(_playAdjacent(-1));
        break;
      case _TvPlayerControl.next:
        unawaited(_playAdjacent(1));
        break;
      case _TvPlayerControl.rewind:
        unawaited(_seekBySeconds(-_arrowSkipTime));
        break;
      case _TvPlayerControl.forward:
        unawaited(_seekBySeconds(_arrowSkipTime));
        break;
      case _TvPlayerControl.danmaku:
        _toggleDanmaku();
        break;
      case _TvPlayerControl.playlist:
        _openPlaylist();
        break;
    }
    _scheduleHideControls();
  }

  // ---------------------------------------------------------------------------
  // 选集面板
  // ---------------------------------------------------------------------------

  int _episodeCount(int road) {
    final roadList = _videoPageController.roadList;
    if (road < 0 || road >= roadList.length) return 0;
    return roadList[road].data.length;
  }

  int _currentEpisodeIndexForRoad(int road) {
    final selected = _videoPageController.selectedEpisode;
    final int count = _episodeCount(road);
    if (count <= 0) return 0;
    if (selected.road == road) {
      return (selected.episode - 1).clamp(0, count - 1);
    }
    return 0;
  }

  void _openPlaylist() {
    final selected = _videoPageController.selectedEpisode;
    final int roadCount = _videoPageController.roadList.length;
    final int road = (selected.road >= 0 && selected.road < roadCount)
        ? selected.road
        : 0;
    final int count = _episodeCount(road);
    setState(() {
      _showPlaylist = true;
      _playlistRoad = road;
      if (count > 0) {
        _playlistFocusKind = _PlaylistFocusKind.episode;
        _playlistFocusIndex = _currentEpisodeIndexForRoad(road);
      } else if (roadCount > 0) {
        _playlistFocusKind = _PlaylistFocusKind.road;
        _playlistFocusIndex = road;
      } else {
        _playlistFocusKind = _PlaylistFocusKind.close;
        _playlistFocusIndex = 0;
      }
    });
    _scrollPlaylistToFocused();
  }

  void _closePlaylist() {
    if (!mounted) return;
    setState(() {
      _showPlaylist = false;
    });
    _scheduleHideControls();
  }

  void _scrollPlaylistToFocused() {
    if (_playlistFocusKind != _PlaylistFocusKind.episode) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_playlistScrollController.hasClients) return;
      final m = TvMetrics.of(context);
      final double rowHeight = m.sp(46) + m.sp(8);
      final int row = _playlistFocusIndex ~/ math.max(1, _playlistColumns);
      final double target = (row * rowHeight).clamp(
        0.0,
        _playlistScrollController.position.maxScrollExtent,
      );
      unawaited(
        _playlistScrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _handlePlaylistArrow(LogicalKeyboardKey key) {
    final roadList = _videoPageController.roadList;
    final int roadCount = roadList.length;
    final int road = (_playlistRoad >= 0 && _playlistRoad < roadCount)
        ? _playlistRoad
        : 0;
    final int count = _episodeCount(road);

    switch (_playlistFocusKind) {
      case _PlaylistFocusKind.close:
        if (key == LogicalKeyboardKey.arrowDown) {
          if (roadCount > 1) {
            setState(() {
              _playlistFocusKind = _PlaylistFocusKind.road;
              _playlistFocusIndex = road;
            });
          } else if (count > 0) {
            setState(() {
              _playlistFocusKind = _PlaylistFocusKind.episode;
              _playlistFocusIndex = _currentEpisodeIndexForRoad(road);
            });
            _scrollPlaylistToFocused();
          }
        }
        break;

      case _PlaylistFocusKind.road:
        if (key == LogicalKeyboardKey.arrowLeft) {
          setState(() {
            _playlistFocusIndex =
                (_playlistFocusIndex - 1).clamp(0, roadCount - 1);
          });
        } else if (key == LogicalKeyboardKey.arrowRight) {
          setState(() {
            _playlistFocusIndex =
                (_playlistFocusIndex + 1).clamp(0, roadCount - 1);
          });
        } else if (key == LogicalKeyboardKey.arrowUp) {
          setState(() {
            _playlistFocusKind = _PlaylistFocusKind.close;
          });
        } else if (key == LogicalKeyboardKey.arrowDown) {
          final int targetRoad =
              _playlistFocusIndex.clamp(0, roadCount - 1);
          if (_episodeCount(targetRoad) > 0) {
            setState(() {
              _playlistRoad = targetRoad;
              _playlistFocusKind = _PlaylistFocusKind.episode;
              _playlistFocusIndex = _currentEpisodeIndexForRoad(targetRoad);
            });
            _scrollPlaylistToFocused();
          }
        }
        break;

      case _PlaylistFocusKind.episode:
        final int cols = math.max(1, _playlistColumns);
        if (key == LogicalKeyboardKey.arrowLeft) {
          if (_playlistFocusIndex > 0) {
            setState(() => _playlistFocusIndex--);
            _scrollPlaylistToFocused();
          }
        } else if (key == LogicalKeyboardKey.arrowRight) {
          if (_playlistFocusIndex < count - 1) {
            setState(() => _playlistFocusIndex++);
            _scrollPlaylistToFocused();
          }
        } else if (key == LogicalKeyboardKey.arrowUp) {
          if (_playlistFocusIndex >= cols) {
            setState(() => _playlistFocusIndex -= cols);
            _scrollPlaylistToFocused();
          } else if (roadCount > 1) {
            setState(() {
              _playlistFocusKind = _PlaylistFocusKind.road;
              _playlistFocusIndex = road;
            });
          } else {
            setState(() {
              _playlistFocusKind = _PlaylistFocusKind.close;
            });
          }
        } else if (key == LogicalKeyboardKey.arrowDown) {
          if (_playlistFocusIndex + cols < count) {
            setState(() => _playlistFocusIndex += cols);
            _scrollPlaylistToFocused();
          }
        }
        break;
    }
  }

  void _performPlaylistSelection() {
    switch (_playlistFocusKind) {
      case _PlaylistFocusKind.close:
        _closePlaylist();
        break;
      case _PlaylistFocusKind.road:
        final int targetRoad = _playlistFocusIndex.clamp(
          0,
          math.max(0, _videoPageController.roadList.length - 1),
        );
        setState(() {
          _playlistRoad = targetRoad;
          _playlistFocusKind = _PlaylistFocusKind.episode;
          _playlistFocusIndex = _currentEpisodeIndexForRoad(targetRoad);
        });
        _scrollPlaylistToFocused();
        break;
      case _PlaylistFocusKind.episode:
        final int episode = _playlistFocusIndex + 1;
        final int road = _playlistRoad;
        final selected = _videoPageController.selectedEpisode;
        _closePlaylist();
        if (selected.episode == episode && selected.road == road) return;
        unawaited(_changeEpisode(episode, road: road));
        break;
    }
  }

  void _selectPlaylistEpisode(int index, int road) {
    _closePlaylist();
    final selected = _videoPageController.selectedEpisode;
    if (selected.episode == index + 1 && selected.road == road) return;
    unawaited(_changeEpisode(index + 1, road: road));
  }

  void _selectPlaylistRoad(int road) {
    setState(() {
      _playlistRoad = road;
      _playlistFocusKind = _PlaylistFocusKind.episode;
      _playlistFocusIndex = _currentEpisodeIndexForRoad(road);
    });
    _scrollPlaylistToFocused();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  String _formatDuration(Duration duration) {
    if (duration.isNegative) duration = Duration.zero;
    final int hours = duration.inHours;
    final String minutes =
        duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final String seconds =
        duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '${duration.inMinutes}:$seconds';
  }

  String get _bangumiTitle {
    final nameCn = _videoPageController.bangumiItem.nameCn.trim();
    if (nameCn.isNotEmpty) return nameCn;
    final name = _videoPageController.bangumiItem.name.trim();
    if (name.isNotEmpty) return name;
    if (_videoPageController.title.trim().isNotEmpty) {
      return _videoPageController.title.trim();
    }
    return '正在播放';
  }

  String get _episodeTitle {
    final selection = _videoPageController.playbackEpisode;
    final ref = _videoPageController.resolveEpisode(selection);
    final title = ref?.displayTitle.trim() ?? '';
    if (title.isNotEmpty) return title;
    return '第 ${selection.episode} 集';
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Observer(
      builder: (context) {
        final String? error = _videoPageController.errorMessage;
        final bool loading = _videoPageController.loading ||
            _playerController.playback.loading;
        final bool canPop =
            error != null || loading || (!_showPlaylist && !_showControls);
        return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _handleBackPressed();
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Focus(
              key: _keyboardKey,
              focusNode: _keyboardFocus,
              autofocus: true,
              onKeyEvent: _onKeyEvent,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_showPlaylist) return;
                  if (_showControls) {
                    _hideControls();
                  } else {
                    _showControlsOverlay();
                  }
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: PlayerItemSurface(
                            playerController: _playerController,
                          ),
                        ),
                      ),
                    ),
                    _buildDanmakuLayer(),
                    Positioned.fill(
                      child: AnimatedOpacity(
                        opacity: (_showControls || _showPlaylist) ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: IgnorePointer(
                          ignoring: !_showControls || _showPlaylist,
                          child: Observer(
                            builder: (context) =>
                                _buildControlsOverlay(context, m),
                          ),
                        ),
                      ),
                    ),
                    if (_playerController.playback.isBuffering &&
                        !loading &&
                        error == null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: SizedBox(
                              width: m.sp(44),
                              height: m.sp(44),
                              child: CircularProgressIndicator(
                                color: Colors.white.withValues(alpha: 0.85),
                                strokeWidth: 3.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_seekFeedbackText != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              padding: EdgeInsets.all(m.sp(22)),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.54),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                _seekFeedbackText!,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: m.sp(18),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_showPlaylist)
                      Positioned.fill(
                        child: _buildPlaylistOverlay(context, m),
                      ),
                    if (loading && error == null)
                      Positioned.fill(child: _buildLoadingOverlay(m)),
                    if (error != null)
                      Positioned.fill(child: _buildErrorOverlay(m, error)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDanmakuLayer() {
    return Positioned.fill(
      child: IgnorePointer(
        child: DanmakuScreen(
          createdController: (DanmakuController controller) {
            _playerController.danmaku.canvasController = controller;
            _danmakuCanvasReady = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _playerController.updateDanmakuSpeed();
            });
          },
          option: DanmakuOption(
            hideTop: _hideTop,
            hideScroll: _hideScroll,
            hideBottom: _hideBottom,
            area: _danmakuArea,
            opacity: _opacity,
            fontSize: _danmakuFontSize,
            duration: _danmakuDuration,
            lineHeight: _danmakuLineHeight,
            strokeWidth: _danmakuBorder ? _danmakuBorderSize : 0.0,
            fontWeight: _danmakuFontWeight,
            massiveMode: _massiveMode,
            fontFamily: _danmakuUseSystemFont ? null : customAppFontFamily,
          ),
        ),
      ),
    );
  }

  Widget _buildControlsOverlay(BuildContext context, TvMetrics m) {
    final playback = _playerController.playback;
    final Duration position = playback.currentPosition;
    final Duration duration = playback.duration;
    final double progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final bool playing = playback.playing;
    final bool danmakuOn = _playerController.danmaku.danmakuOn;
    final bool showFocus = _showControls && !_showPlaylist;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          m.sp(56),
          m.sp(80),
          m.sp(56),
          m.sp(40),
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.0),
              Colors.black.withValues(alpha: 0.54),
              Colors.black.withValues(alpha: 0.92),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    _bangumiTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: m.sp(22),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: m.sp(10)),
                if (!playing)
                  Icon(
                    Icons.pause_circle_outline_rounded,
                    size: m.sp(20),
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
              ],
            ),
            SizedBox(height: m.sp(4)),
            Text(
              _episodeTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: m.sp(16),
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: m.sp(16)),
            Row(
              children: [
                SizedBox(
                  width: m.sp(92),
                  child: Text(
                    _formatDuration(position),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: m.sp(15),
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: TvProgressBar(
                      progress: progress,
                      focused: showFocus &&
                          _focusedControl == _TvPlayerControl.progress,
                      metrics: m,
                    ),
                  ),
                ),
                SizedBox(
                  width: m.sp(92),
                  child: Text(
                    _formatDuration(duration),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: m.sp(15),
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: m.sp(14)),
            Row(
              children: [
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.prev,
                  icon: Icons.skip_previous_rounded,
                  label: '上一集',
                  showFocus: showFocus,
                ),
                SizedBox(width: m.sp(10)),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.rewind,
                  icon: Icons.fast_rewind_rounded,
                  label: '快退 $_arrowSkipTime 秒',
                  showFocus: showFocus,
                ),
                SizedBox(width: m.sp(10)),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.playPause,
                  icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  label: playing ? '暂停' : '播放',
                  primary: true,
                  showFocus: showFocus,
                ),
                SizedBox(width: m.sp(10)),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.forward,
                  icon: Icons.fast_forward_rounded,
                  label: '快进 $_arrowSkipTime 秒',
                  showFocus: showFocus,
                ),
                SizedBox(width: m.sp(10)),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.next,
                  icon: Icons.skip_next_rounded,
                  label: '下一集',
                  showFocus: showFocus,
                ),
                const Spacer(),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.danmaku,
                  icon: danmakuOn
                      ? Icons.subtitles_rounded
                      : Icons.subtitles_off_rounded,
                  label: danmakuOn ? '弹幕 开' : '弹幕 关',
                  showFocus: showFocus,
                ),
                SizedBox(width: m.sp(10)),
                _buildTransportButton(
                  m,
                  control: _TvPlayerControl.playlist,
                  icon: Icons.playlist_play_rounded,
                  label: '选集',
                  showFocus: showFocus,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransportButton(
    TvMetrics m, {
    required _TvPlayerControl control,
    required IconData icon,
    String? label,
    bool primary = false,
    required bool showFocus,
  }) {
    final bool focused = showFocus && _focusedControl == control;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_focusedControl != control) {
          setState(() {
            _focusedControl = control;
            if (control != _TvPlayerControl.progress) {
              _lastBottomControl = control;
            }
          });
        }
        _activateFocusedControl();
      },
      child: AnimatedScale(
        scale: focused ? 1.07 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: m.sp(primary ? 18 : 13),
            vertical: m.sp(10),
          ),
          decoration: BoxDecoration(
            color: focused
                ? Colors.white.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(m.sp(16)),
            border: Border.all(
              color: focused ? TvColors.primary : Colors.transparent,
              width: 2,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: TvColors.focusGlow,
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: m.sp(primary ? 28 : 23)),
              if (label != null) ...[
                SizedBox(width: m.sp(7)),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: m.sp(15),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistOverlay(BuildContext context, TvMetrics m) {
    final roadList = _videoPageController.roadList;
    final int roadCount = roadList.length;
    final int road = (_playlistRoad >= 0 && _playlistRoad < roadCount)
        ? _playlistRoad
        : 0;
    final List<String> episodes = roadCount > 0
        ? roadList[road].identifier
        : const <String>[];
    final double panelWidth =
        MediaQuery.sizeOf(context).width * (m.scale < 0.85 ? 0.5 : 0.42);
    final int columns = m.scale < 0.85 ? 3 : 4;
    _playlistColumns = columns;
    final active = _videoPageController.playbackEpisode;
    final String sourceName = _videoPageController.isOfflineMode
        ? '本地缓存'
        : _videoPageController.currentPlugin.name;

    final List<Widget> rows = [];
    for (var start = 0; start < episodes.length; start += columns) {
      final List<Widget> cells = [];
      for (var i = start; i < start + columns; i++) {
        if (i < episodes.length) {
          final bool isCurrent = road == active.road && (i + 1) == active.episode;
          final bool isFocused = _playlistFocusKind == _PlaylistFocusKind.episode &&
              _playlistFocusIndex == i;
          cells.add(
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _selectPlaylistEpisode(i, road),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: m.sp(46),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: m.sp(6)),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? TvColors.primaryContainer
                        : (isCurrent
                            ? Colors.white.withValues(alpha: 0.16)
                            : Colors.white.withValues(alpha: 0.05)),
                    borderRadius: BorderRadius.circular(m.sp(10)),
                    border: Border.all(
                      color: isFocused ? TvColors.primary : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: isFocused
                        ? [
                            BoxShadow(
                              color: TvColors.primary.withValues(alpha: 0.3),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    episodes[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isFocused
                          ? TvColors.onPrimaryContainer
                          : Colors.white,
                      fontSize: m.sp(14),
                      fontWeight: isCurrent || isFocused
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        } else {
          cells.add(const Expanded(child: SizedBox.shrink()));
        }
        if (i < start + columns - 1) {
          cells.add(SizedBox(width: m.sp(8)));
        }
      }
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: m.sp(8)),
          child: Row(children: cells),
        ),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _closePlaylist,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.48)),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: panelWidth,
            height: double.infinity,
            padding: EdgeInsets.all(m.sp(28)),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.90),
              border: Border(
                left: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '选集',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: m.sp(24),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: m.sp(4)),
                          Text(
                            '$sourceName · ${_videoPageController.title.isNotEmpty ? _videoPageController.title : _bangumiTitle}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: m.sp(14),
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _closePlaylist,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        padding: EdgeInsets.all(m.sp(9)),
                        decoration: BoxDecoration(
                          color: _playlistFocusKind == _PlaylistFocusKind.close
                              ? TvColors.primaryContainer
                              : Colors.white.withValues(alpha: 0.07),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                _playlistFocusKind == _PlaylistFocusKind.close
                                    ? TvColors.primary
                                    : Colors.transparent,
                            width: 2,
                          ),
                          boxShadow:
                              _playlistFocusKind == _PlaylistFocusKind.close
                                  ? [
                                      BoxShadow(
                                        color: TvColors.focusGlow,
                                        blurRadius: 12,
                                      ),
                                    ]
                                  : null,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: m.sp(20),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: m.sp(16)),
                if (roadCount > 1) ...[
                  Wrap(
                    spacing: m.sp(8),
                    runSpacing: m.sp(8),
                    children: [
                      for (var i = 0; i < roadCount; i++)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _selectPlaylistRoad(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            padding: EdgeInsets.symmetric(
                              horizontal: m.sp(14),
                              vertical: m.sp(8),
                            ),
                            decoration: BoxDecoration(
                              color: i == _playlistRoad
                                  ? TvColors.primaryContainer
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(m.sp(12)),
                              border: Border.all(
                                color: _playlistFocusKind ==
                                            _PlaylistFocusKind.road &&
                                        _playlistFocusIndex == i
                                    ? TvColors.primary
                                    : Colors.transparent,
                                width: 2,
                              ),
                              boxShadow: _playlistFocusKind ==
                                          _PlaylistFocusKind.road &&
                                      _playlistFocusIndex == i
                                  ? [
                                      BoxShadow(
                                        color: TvColors.focusGlow,
                                        blurRadius: 12,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              roadList[i].name,
                              style: TextStyle(
                                color: i == _playlistRoad
                                    ? TvColors.onPrimaryContainer
                                    : Colors.white.withValues(alpha: 0.82),
                                fontSize: m.sp(14),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: m.sp(12)),
                ],
                Expanded(
                  child: episodes.isEmpty
                      ? Center(
                          child: Text(
                            '暂无可播放剧集',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: m.sp(16),
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          controller: _playlistScrollController,
                          physics: const ClampingScrollPhysics(),
                          child: Column(children: rows),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingOverlay(TvMetrics m) {
    final bool resolving = _videoPageController.loading;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: TvColors.primary),
            SizedBox(height: m.sp(14)),
            Text(
              resolving ? '视频资源解析中' : '播放器加载中',
              style: TextStyle(color: Colors.white, fontSize: m.sp(17)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorOverlay(TvMetrics m, String error) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.72),
      child: Center(
        child: Container(
          width: m.sp(720),
          padding: EdgeInsets.symmetric(
            horizontal: m.sp(36),
            vertical: m.sp(32),
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(m.sp(18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: TvColors.primary,
                size: m.sp(52),
              ),
              SizedBox(height: m.sp(12)),
              Text(
                '无法播放',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: m.sp(22),
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: m.sp(8)),
              Text(
                error,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: m.sp(15),
                  height: 1.4,
                ),
              ),
              SizedBox(height: m.sp(18)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white.withValues(alpha: 0.86),
                    size: m.sp(22),
                  ),
                  SizedBox(width: m.sp(6)),
                  Text(
                    '按确定键重试 · 返回键退出',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: m.sp(16),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 电视端进度条样式：聚焦时加粗并高亮。
class TvProgressBar extends StatelessWidget {
  const TvProgressBar({
    super.key,
    required this.progress,
    required this.focused,
    required this.metrics,
  });

  final double progress;
  final bool focused;
  final TvMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final double barHeight = focused ? m.sp(10) : m.sp(6);
    final double thumbSize = focused ? m.sp(22) : m.sp(14);
    return Container(
      height: m.sp(34),
      padding: EdgeInsets.symmetric(horizontal: m.sp(4)),
      decoration: focused
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(m.sp(17)),
              boxShadow: [
                BoxShadow(
                  color: TvColors.primary.withValues(alpha: 0.35),
                  blurRadius: 14,
                ),
              ],
            )
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;
          final double clamped = progress.clamp(0.0, 1.0);
          final double thumbLeft =
              (width - thumbSize) * clamped;
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: barHeight,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(m.sp(8)),
                ),
              ),
              Container(
                width: math.max(0.0, width * clamped),
                height: barHeight,
                decoration: BoxDecoration(
                  color: focused ? TvColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(m.sp(8)),
                ),
              ),
              Positioned(
                left: thumbLeft.clamp(0.0, math.max(0.0, width - thumbSize)),
                child: Container(
                  width: thumbSize,
                  height: thumbSize,
                  decoration: BoxDecoration(
                    color: focused ? TvColors.primary : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: focused ? 2 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}