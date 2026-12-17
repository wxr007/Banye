import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:banye/bean/appbar/sys_app_bar.dart';
import 'package:banye/bean/dialog/dialog_helper.dart';
import 'package:banye/pages/my/my_controller.dart';
import 'package:banye/pages/onboarding/steps/disclaimer_step.dart';
import 'package:banye/pages/onboarding/steps/mirror_settings_step.dart';
import 'package:banye/pages/onboarding/steps/plugin_shop_step.dart';
import 'package:banye/pages/onboarding/steps/update_source_step.dart';
import 'package:banye/plugins/plugins_controller.dart';
import 'package:banye/services/platform/app_exit.dart';
import 'package:banye/services/platform/tv_mode.dart';
import 'package:banye/services/storage/storage.dart';
import 'package:banye/services/update/startup_update_check.dart';
import 'package:banye/tv/tv_focusable.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.pluginsController,
    required this.myController,
  });

  final PluginsController pluginsController;
  final MyController myController;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

enum _OnboardingStep {
  welcome('使用约定'),
  updates('更新来源'),
  mirrors('访问加速'),
  rules('添加规则');

  const _OnboardingStep(this.label);

  final String label;
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pageController = PageController();
  final _tvPrimaryFocus = FocusNode(debugLabel: 'OnboardingPrimary');
  final _tvSecondaryFocus = FocusNode(debugLabel: 'OnboardingSecondary');
  final _tvGithubFocus = FocusNode(debugLabel: 'OnboardingGithub');
  final _tvFDroidFocus = FocusNode(debugLabel: 'OnboardingFDroid');
  final _steps = [
    _OnboardingStep.welcome,
    if (Platform.isAndroid) _OnboardingStep.updates,
    _OnboardingStep.mirrors,
    _OnboardingStep.rules,
  ];
  int _currentIndex = 0;
  bool _agreed = false;
  bool _busy = false;
  late bool _useGithubUpdate;

  PluginsController get _pluginsController => widget.pluginsController;
  bool get _isLastStep => _currentIndex == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    _useGithubUpdate = GStorage.getSetting(SettingsKeys.autoUpdate);
    if (TvMode.isTv) {
      _requestStepFocus(0);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _tvPrimaryFocus.dispose();
    _tvSecondaryFocus.dispose();
    _tvGithubFocus.dispose();
    _tvFDroidFocus.dispose();
    super.dispose();
  }

  Widget _buildStep(_OnboardingStep step) => switch (step) {
        _OnboardingStep.welcome => const DisclaimerStep(),
        _OnboardingStep.updates => UpdateSourceStep(
            useGithubUpdate: _useGithubUpdate,
            onChanged: (value) {
              setState(() => _useGithubUpdate = value);
              unawaited(GStorage.putSetting(SettingsKeys.autoUpdate, value));
            },
            tvMode: TvMode.isTv,
            githubFocusNode: _tvGithubFocus,
            fDroidFocusNode: _tvFDroidFocus,
          ),
        _OnboardingStep.mirrors => const MirrorSettingsStep(),
        _OnboardingStep.rules => PluginShopStep(controller: _pluginsController),
      };

  String get _primaryLabel => !_agreed
      ? '同意并继续'
      : _isLastStep
          ? '开始使用'
          : '继续';

  Future<void> _navigate({required bool forward}) async {
    if (_busy || (!forward && _currentIndex == 0)) return;
    _busy = true;
    try {
      if (forward && !_agreed) setState(() => _agreed = true);
      if (forward && _isLastStep) {
        await _finish();
      } else {
        await _goToPage(_currentIndex + (forward ? 1 : -1));
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _goToPage(int index) async {
    final bool isTv = TvMode.isTv;
    if (!isTv) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubicEmphasized,
      );
    }
    if (isTv) {
      _requestStepFocus(index);
    }
  }

  void _requestStepFocus(int index, {int attempt = 0}) {
    if (!TvMode.isTv || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final step = _steps[index];
      final FocusNode target;
      if (step == _OnboardingStep.updates) {
        target = _useGithubUpdate ? _tvGithubFocus : _tvFDroidFocus;
      } else {
        target = _tvPrimaryFocus;
      }
      if (target.context != null) {
        target.requestFocus();
        return;
      }
      if (attempt < 4) {
        _requestStepFocus(index, attempt: attempt + 1);
      } else if (_tvPrimaryFocus.context != null) {
        _tvPrimaryFocus.requestFocus();
      }
    });
  }

  /// 电视端遥控器方向键：显式管理页面内焦点，保证任何情况下都能回到
  /// 「继续 / 开始使用」按钮，不被 PageView 或滚动区域吞掉焦点。
  KeyEventResult _handleTvKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (isTvBackKey(event.logicalKey)) {
      if (event is KeyDownEvent && _currentIndex > 0) {
        unawaited(_navigate(forward: false));
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final TraversalDirection? direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;

    final current = FocusManager.instance.primaryFocus;
    if (current == null) {
      _requestStepFocus(_currentIndex);
      return KeyEventResult.handled;
    }

    if (current == _tvPrimaryFocus) {
      if (direction == TraversalDirection.left) {
        _tvSecondaryFocus.requestFocus();
      } else if (direction == TraversalDirection.up) {
        _focusContentFromBottomBar();
      }
      return KeyEventResult.handled;
    }
    if (current == _tvSecondaryFocus) {
      if (direction == TraversalDirection.right) {
        _tvPrimaryFocus.requestFocus();
      } else if (direction == TraversalDirection.up) {
        _focusContentFromBottomBar();
      }
      return KeyEventResult.handled;
    }

    if (_steps[_currentIndex] == _OnboardingStep.updates) {
      if (current == _tvGithubFocus) {
        if (direction == TraversalDirection.down) {
          _tvFDroidFocus.requestFocus();
        }
        return KeyEventResult.handled;
      }
      if (current == _tvFDroidFocus) {
        if (direction == TraversalDirection.up) {
          _tvGithubFocus.requestFocus();
        } else if (direction == TraversalDirection.down) {
          _tvPrimaryFocus.requestFocus();
        }
        return KeyEventResult.handled;
      }
    }

    final bool moved = current.focusInDirection(direction);
    if (!moved && direction == TraversalDirection.down) {
      _tvPrimaryFocus.requestFocus();
    }
    return KeyEventResult.handled;
  }

  void _focusContentFromBottomBar() {
    final step = _steps[_currentIndex];
    if (step == _OnboardingStep.updates) {
      final target = _useGithubUpdate ? _tvGithubFocus : _tvFDroidFocus;
      if (target.context != null) {
        target.requestFocus();
      } else {
        _requestStepFocus(_currentIndex);
      }
      return;
    }
    if (step == _OnboardingStep.welcome) return;
    final moved = _tvPrimaryFocus.focusInDirection(TraversalDirection.up);
    if (!moved) {
      _tvPrimaryFocus.requestFocus();
    }
  }

  Future<void> _finish() async {
    if (_pluginsController.pluginList.isEmpty) {
      final bool confirmed;
      if (TvMode.isTv) {
        confirmed = await showTvConfirmDialog(
          context,
          title: '暂不添加规则？',
          message: '没有规则时无法搜索和播放番剧。之后也可以在规则管理中添加。',
          cancelLabel: '返回添加',
          confirmLabel: '仍然继续',
        );
      } else {
        confirmed = await KazumiDialog.show<bool>(
              context: context,
              builder: (_) => const _SkipRulesDialog(),
            ) ==
            true;
      }
      if (!confirmed) return;
    }
    await GStorage.putSetting(SettingsKeys.onboardingCompleted, true);
    if (!mounted) return;
    final myController = widget.myController;
    unawaited(runStartupUpdateCheck(
      isEnabled: () => GStorage.getSetting(SettingsKeys.autoUpdate),
      checkForUpdate: () => myController.checkUpdate(type: 'auto'),
    ));
    context.navigate(TvMode.isTv
        ? '/tv'
        : GStorage.getSetting(SettingsKeys.defaultStartupPage));
  }

  Widget _buildBottomBar(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final stacked = constraints.maxWidth < 320 ||
          MediaQuery.textScalerOf(context).scale(16) > 24;
      final VoidCallback onSecondary =
          _currentIndex == 0 ? AppExit.quit : () => _navigate(forward: false);
      if (TvMode.isTv) {
        final primary = _TvOnboardingButton(
          focusNode: _tvPrimaryFocus,
          primary: true,
          onTap: () => _navigate(forward: true),
          icon: _isLastStep ? Icons.check_rounded : Icons.arrow_forward_rounded,
          label: _primaryLabel,
        );
        final secondary = _TvOnboardingButton(
          focusNode: _tvSecondaryFocus,
          onTap: onSecondary,
          label: _currentIndex == 0 ? '退出' : '上一步',
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [primary, const SizedBox(height: 8), secondary],
                )
              : Row(children: [
                  secondary,
                  const SizedBox(width: 16),
                  const Spacer(),
                  primary,
                ]),
        );
      }
      final secondary = TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(88, 56),
          foregroundColor: theme.colorScheme.onSurfaceVariant,
        ),
        onPressed: onSecondary,
        child: Text(_currentIndex == 0 ? '退出' : '上一步'),
      );
      final primary = FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(176, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        onPressed: () => _navigate(forward: true),
        iconAlignment: IconAlignment.end,
        icon: Icon(
            _isLastStep ? Icons.check_rounded : Icons.arrow_forward_rounded),
        label: Text(_primaryLabel),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: stacked
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [primary, const SizedBox(height: 4), secondary],
              )
            : Row(children: [
                secondary,
                const SizedBox(width: 16),
                const Spacer(),
                primary,
              ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget scaffold = Scaffold(
      appBar: const SysAppBar(),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1184),
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
              child: Column(
                children: [
                  _OnboardingProgress(
                    labels: _steps.map((step) => step.label).toList(),
                    currentIndex: _currentIndex,
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics:
                          _agreed ? null : const NeverScrollableScrollPhysics(),
                      onPageChanged: (index) {
                        setState(() => _currentIndex = index);
                        if (TvMode.isTv) {
                          _requestStepFocus(index);
                        }
                      },
                      children: _steps.map(_buildStep).toList(),
                    ),
                  ),
                  _buildBottomBar(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) unawaited(_navigate(forward: false));
      },
      child: TvMode.isTv
          ? Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _handleTvKeyEvent,
              child: scaffold,
            )
          : scaffold,
    );
  }
}

class _TvOnboardingButton extends StatelessWidget {
  const _TvOnboardingButton({
    required this.focusNode,
    required this.onTap,
    required this.label,
    this.icon,
    this.primary = false,
  });

  final FocusNode focusNode;
  final VoidCallback onTap;
  final String label;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return TvFocusBuilder(
      focusNode: focusNode,
      onTap: onTap,
      builder: (context, focused) {
        final Color background = primary
            ? colors.primary
            : (focused ? colors.primaryContainer : colors.surfaceContainerLow);
        final Color foreground = primary
            ? colors.onPrimary
            : (focused ? colors.onPrimaryContainer : colors.onSurfaceVariant);
        return AnimatedScale(
          scale: focused ? 1.05 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            constraints: BoxConstraints(
              minHeight: 56,
              minWidth: primary ? 176 : 104,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: primary ? 24 : 18,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: focused
                    ? (primary ? colors.onPrimary : colors.primary)
                    : (primary
                        ? Colors.transparent
                        : colors.outlineVariant.withValues(alpha: 0.4)),
                width: focused ? 3 : 1,
              ),
              boxShadow: focused
                  ? [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.42),
                        blurRadius: 22,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 10),
                  Icon(icon, color: foreground, size: 22),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SkipRulesDialog extends StatelessWidget {
  const _SkipRulesDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(maxWidth: 560),
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('暂不添加规则？'),
        content: const Text(
          '没有规则时无法搜索和播放番剧。之后也可以在规则管理中添加。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('仍然继续'),
          ),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('返回添加'),
          ),
        ],
      );
}

class _OnboardingProgress extends StatelessWidget {
  const _OnboardingProgress({
    required this.labels,
    required this.currentIndex,
  });

  final List<String> labels;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      label:
          '第 ${currentIndex + 1} 步，共 ${labels.length} 步，${labels[currentIndex]}',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Column(
            children: [
              Row(children: [
                Expanded(
                  child: Text(labels[currentIndex],
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary, fontWeight: FontWeight.w700)),
                ),
                Text('${currentIndex + 1} / ${labels.length}',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeInOutCubicEmphasized,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= currentIndex
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
