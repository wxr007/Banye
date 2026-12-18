import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:banye/bean/card/network_img_layer.dart';
import 'package:banye/modules/bangumi/bangumi_item.dart';
import 'package:banye/tv/tv_theme.dart';

/// 遥控器确定键对应的逻辑按键集合。
bool isTvActivateKey(LogicalKeyboardKey key) {
  return key == LogicalKeyboardKey.select ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.space ||
      key == LogicalKeyboardKey.gameButtonA;
}

bool isTvBackKey(LogicalKeyboardKey key) {
  return key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack;
}

/// 提供焦点状态给 builder 的基础焦点组件。
///
/// 负责：遥控器方向键焦点移动（依赖 Flutter 默认方向焦点遍历）、确定键激活、
/// 获得焦点时自动滚动到可见区域。
class TvFocusBuilder extends StatefulWidget {
  const TvFocusBuilder({
    super.key,
    required this.builder,
    this.onTap,
    this.autofocus = false,
    this.focusNode,
    this.onFocusChange,
    this.canRequestFocus = true,
  });

  final Widget Function(BuildContext context, bool focused) builder;
  final VoidCallback? onTap;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;
  final bool canRequestFocus;

  @override
  State<TvFocusBuilder> createState() => _TvFocusBuilderState();
}

class _TvFocusBuilderState extends State<TvFocusBuilder> {
  FocusNode? _internalNode;
  bool _focused = false;

  FocusNode get _node =>
      widget.focusNode ??
      (_internalNode ??= FocusNode(debugLabel: 'TvFocusable'));

  @override
  void initState() {
    super.initState();
    _node.addListener(_handleFocusChange);
    _focused = _node.hasFocus;
  }

  @override
  void didUpdateWidget(covariant TvFocusBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChange);
      if (oldWidget.focusNode == null) {
        _internalNode?.removeListener(_handleFocusChange);
        _internalNode?.dispose();
        _internalNode = null;
      }
      _node.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_handleFocusChange);
    _internalNode?.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    final bool focused = _node.hasFocus;
    if (focused != _focused) {
      setState(() => _focused = focused);
    }
    widget.onFocusChange?.call(focused);
    if (focused) {
      _ensureVisible();
    }
  }

  void _ensureVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final scrollable = Scrollable.maybeOf(context);
        if (scrollable == null) return;
        final box = context.findRenderObject();
        final scrollBox = scrollable.context.findRenderObject();
        if (box is! RenderBox || scrollBox is! RenderBox) return;
        final offset = box.localToGlobal(Offset.zero, ancestor: scrollBox);
        final double bottom = offset.dy + box.size.height;
        final double right = offset.dx + box.size.width;
        if (offset.dy < 0 ||
            bottom > scrollBox.size.height ||
            offset.dx < 0 ||
            right > scrollBox.size.width) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: 0.5,
            alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
          );
        }
      } catch (_) {
        // 滚动定位失败不应影响焦点。
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _node,
      autofocus: widget.autofocus,
      canRequestFocus: widget.canRequestFocus,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            widget.onTap != null &&
            isTvActivateKey(event.logicalKey)) {
          widget.onTap!.call();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: widget.builder(context, _focused),
      ),
    );
  }
}

/// 卡片/海报式焦点组件：聚焦时放大、显示主题色描边与光晕（对齐 KazumiTV 的 TVCardButtonStyle）。
class TvFocusable extends StatelessWidget {
  const TvFocusable({
    super.key,
    required this.child,
    this.onTap,
    this.autofocus = false,
    this.focusNode,
    this.scale = 1.045,
    this.borderRadius = 12,
    this.showBorder = true,
    this.focusedBorderColor,
    this.alignment = Alignment.center,
    this.onFocusChange,
    this.canRequestFocus = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final FocusNode? focusNode;
  final double scale;
  final double borderRadius;
  final bool showBorder;
  final Color? focusedBorderColor;
  final Alignment alignment;
  final ValueChanged<bool>? onFocusChange;
  final bool canRequestFocus;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return TvFocusBuilder(
      onTap: onTap,
      autofocus: autofocus,
      focusNode: focusNode,
      onFocusChange: onFocusChange,
      canRequestFocus: canRequestFocus,
      builder: (context, focused) {
        return AnimatedScale(
          scale: focused ? scale : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          alignment: alignment,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: showBorder
                  ? Border.all(
                      color: focused
                          ? (focusedBorderColor ??
                              TvColors.primary.withValues(alpha: 0.88))
                          : Colors.transparent,
                      width: 2.5,
                    )
                  : null,
              boxShadow: focused
                  ? [
                      BoxShadow(
                        color: TvColors.focusGlow,
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: TvColors.primary.withValues(alpha: 0.22),
                        blurRadius: 26,
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(borderRadius: radius, child: child),
          ),
        );
      },
    );
  }
}

/// 胶囊按钮焦点组件（顶部导航、筛选标签、弹窗按钮），对齐 TVPillButtonStyle。
class TvPill extends StatelessWidget {
  const TvPill({
    super.key,
    required this.child,
    this.onTap,
    this.autofocus = false,
    this.focusNode,
    this.selected = false,
    this.padding,
    this.borderRadius = 18,
    this.onFocusChange,
    this.selectedBackgroundColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool selected;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final ValueChanged<bool>? onFocusChange;
  final Color? selectedBackgroundColor;

  @override
  Widget build(BuildContext context) {
    return TvFocusBuilder(
      onTap: onTap,
      autofocus: autofocus,
      focusNode: focusNode,
      onFocusChange: onFocusChange,
      builder: (context, focused) {
        return AnimatedScale(
          scale: focused ? 1.055 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            padding: padding ??
                const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? (selectedBackgroundColor ??
                      TvColors.primaryContainer.withValues(alpha: 0.95))
                  : (focused ? TvColors.focusFill : Colors.transparent),
              borderRadius: BorderRadius.circular(borderRadius),
              border: selected
                  ? Border.all(
                      color: TvColors.primary
                          .withValues(alpha: focused ? 0.85 : 0.35),
                      width: 1.5,
                    )
                  : null,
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
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: selected
                    ? TvColors.onPrimaryContainer
                    : TvColors.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: selected
                      ? TvColors.onPrimaryContainer
                      : TvColors.textSecondary,
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 竖版番剧卡片（0.65 比例封面 + 标题），对齐 KazumiTV 的 KazumiBangumiCard。
class TvBangumiCard extends StatelessWidget {
  const TvBangumiCard({
    super.key,
    required this.bangumiItem,
    required this.onTap,
    this.autofocus = false,
    this.focusNode,
    this.isCollected = false,
  });

  final BangumiItem bangumiItem;
  final VoidCallback onTap;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool isCollected;

  String get _displayName {
    final String cn = bangumiItem.nameCn.trim();
    if (cn.isNotEmpty) return cn;
    final String origin = bangumiItem.name.trim();
    return origin.isNotEmpty ? origin : '未命名';
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return TvFocusable(
      onTap: onTap,
      autofocus: autofocus,
      focusNode: focusNode,
      borderRadius: m.sp(12),
      alignment: Alignment.topCenter,
      child: Container(
        color: TvColors.surfaceContainerLow,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final double posterHeight = width / 0.65;
            final double maxHeight = constraints.maxHeight;
            final double titleHeight = maxHeight.isFinite
                ? math.max(0.0, maxHeight - posterHeight)
                : m.sp(46);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: posterHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: TvColors.cardBackground,
                        child: NetworkImgLayer(
                          src: bangumiItem.images['large'] ?? '',
                          width: width,
                          height: posterHeight,
                          fit: BoxFit.cover,
                        ),
                      ),
                      if (isCollected)
                        Positioned(
                          top: m.sp(6),
                          right: m.sp(6),
                          child: Container(
                            padding: EdgeInsets.all(m.sp(4)),
                            decoration: BoxDecoration(
                              color: TvColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(color: Colors.black45, blurRadius: 6),
                              ],
                            ),
                            child: Icon(
                              Icons.favorite_rounded,
                              color: TvColors.background,
                              size: m.sp(14),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  height: titleHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(8),
                      vertical: m.sp(5),
                    ),
                    child: Text(
                      _displayName,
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
            );
          },
        ),
      ),
    );
  }
}

/// 电视端提示/空状态卡片。自带焦点，避免页面没有可聚焦控件时遥控器失灵。
class TvMessageCard extends StatelessWidget {
  const TvMessageCard({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.actionLabel,
    this.onTap,
    this.autofocus = true,
  });

  final String title;
  final IconData? icon;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Center(
      child: TvFocusable(
        autofocus: autofocus,
        borderRadius: m.sp(20),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(m.sp(36)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: m.sp(52), color: TvColors.primary),
                SizedBox(height: m.sp(16)),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: TvColors.text,
                  fontSize: m.sp(22),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                SizedBox(height: m.sp(10)),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: TvColors.textSecondary,
                    fontSize: m.sp(15),
                  ),
                ),
              ],
              if (actionLabel != null) ...[
                SizedBox(height: m.sp(18)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: m.sp(18),
                    vertical: m.sp(9),
                  ),
                  decoration: BoxDecoration(
                    color: TvColors.primaryContainer,
                    borderRadius: BorderRadius.circular(m.sp(14)),
                  ),
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      color: TvColors.onPrimaryContainer,
                      fontSize: m.sp(15),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 电视端确认弹窗。
Future<bool> showTvConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black54,
    builder: (dialogContext) => _TvConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
  return result ?? false;
}

class _TvConfirmDialog extends StatefulWidget {
  const _TvConfirmDialog({
    required this.title,
    this.message,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_TvConfirmDialog> createState() => _TvConfirmDialogState();
}

class _TvConfirmDialogState extends State<_TvConfirmDialog> {
  final FocusNode _cancelFocus = FocusNode(debugLabel: 'tv-confirm-cancel');
  final FocusNode _confirmFocus = FocusNode(debugLabel: 'tv-confirm-ok');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _cancelFocus.context != null) {
        _cancelFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _cancelFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (isTvBackKey(event.logicalKey)) {
      if (event is KeyDownEvent) {
        Navigator.of(context).pop(false);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _cancelFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _confirmFocus.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final m = TvMetrics.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(m.sp(48)),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleKeyEvent,
        child: Container(
          constraints: BoxConstraints(maxWidth: m.sp(680)),
          padding: EdgeInsets.all(m.sp(28)),
          decoration: BoxDecoration(
            color: TvColors.surfaceContainer,
            borderRadius: BorderRadius.circular(m.sp(20)),
            border: Border.all(color: TvColors.text.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: TextStyle(
                  color: TvColors.text,
                  fontSize: m.sp(22),
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.message != null && widget.message!.isNotEmpty) ...[
                SizedBox(height: m.sp(12)),
                Text(
                  widget.message!,
                  style: TextStyle(
                    color: TvColors.textSecondary,
                    fontSize: m.sp(16),
                    height: 1.4,
                  ),
                ),
              ],
              SizedBox(height: m.sp(24)),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TvPill(
                    focusNode: _cancelFocus,
                    onTap: () => Navigator.of(context).pop(false),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(20),
                      vertical: m.sp(10),
                    ),
                    child: Text(widget.cancelLabel),
                  ),
                  SizedBox(width: m.sp(12)),
                  TvPill(
                    focusNode: _confirmFocus,
                    selected: true,
                    onTap: () => Navigator.of(context).pop(true),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.sp(20),
                      vertical: m.sp(10),
                    ),
                    child: Text(widget.confirmLabel),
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

/// 按屏幕逻辑宽度计算网格列数。
int tvColumnCount(double width, {int maxColumns = 6}) {
  if (width >= 1500) return maxColumns;
  if (width >= 1150) return (maxColumns < 6 ? maxColumns : 6);
  if (width >= 900) return 5;
  if (width >= 660) return 4;
  return 3;
}

/// 16:9 卡片网格列数。
int tvWideColumnCount(double width) {
  if (width >= 1400) return 4;
  if (width >= 1000) return 3;
  return 2;
}
