import 'package:flutter/material.dart';
import 'package:banye/pages/onboarding/onboarding_step_layout.dart';
import 'package:banye/tv/tv_focusable.dart';

class UpdateSourceStep extends StatelessWidget {
  const UpdateSourceStep({
    super.key,
    required this.useGithubUpdate,
    required this.onChanged,
    this.tvMode = false,
    this.githubFocusNode,
    this.fDroidFocusNode,
  });

  final bool useGithubUpdate;
  final ValueChanged<bool> onChanged;

  /// 电视端使用显式焦点卡片，避免 RadioListTile 在遥控器方向键下焦点丢失。
  final bool tvMode;
  final FocusNode? githubFocusNode;
  final FocusNode? fDroidFocusNode;

  @override
  Widget build(BuildContext context) {
    final options = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OptionCard(
          icon: Icons.rocket_launch_rounded,
          title: 'GitHub',
          description: '在应用内检查并获取新版本，适合大多数用户。',
          value: true,
          selected: useGithubUpdate,
          recommended: true,
          tvMode: tvMode,
          focusNode: tvMode ? githubFocusNode : null,
          onTap: tvMode ? () => onChanged(true) : null,
        ),
        const SizedBox(height: 12),
        _OptionCard(
          icon: Icons.storefront_rounded,
          title: 'F-Droid',
          description: '由 F-Droid 商店管理更新，应用内不再自动检查。',
          value: false,
          selected: !useGithubUpdate,
          tvMode: tvMode,
          focusNode: tvMode ? fDroidFocusNode : null,
          onTap: tvMode ? () => onChanged(false) : null,
        ),
        const OnboardingHint(text: '可在「设置 → 更新设置」中调整。'),
      ],
    );

    return OnboardingStepLayout(
      leading: const OnboardingStepIcon(
        icon: Icons.system_update_rounded,
        shape: OnboardingIconShape.cookie,
      ),
      title: '以你的方式更新',
      subtitle: '选择在应用内检查 GitHub 更新，或由 F-Droid 商店管理。',
      child: tvMode
          ? options
          : RadioGroup<bool>(
              groupValue: useGithubUpdate,
              onChanged: (value) {
                if (value != null) onChanged(value);
              },
              child: options,
            ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.value,
    required this.selected,
    this.recommended = false,
    this.tvMode = false,
    this.focusNode,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool value;
  final bool selected;
  final bool recommended;
  final bool tvMode;
  final FocusNode? focusNode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (tvMode) {
      return _buildTvCard(context);
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground =
        selected ? colors.onSecondaryContainer : colors.onSurface;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeInOutCubicEmphasized,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color:
            selected ? colors.secondaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(selected ? 20 : 28),
        border: Border.all(
          color: selected ? colors.secondary : Colors.transparent,
          width: 2,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: RadioListTile<bool>(
          value: value,
          controlAffinity: ListTileControlAffinity.trailing,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          secondary: Icon(icon, size: 28, color: foreground),
          title: Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title,
                  style: theme.textTheme.titleLarge?.copyWith(
                      color: foreground, fontWeight: FontWeight.w700)),
              if (recommended)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: ShapeDecoration(
                      color: colors.tertiaryContainer,
                      shape: const StadiumBorder()),
                  child: Text('推荐',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: colors.onTertiaryContainer)),
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected ? foreground : colors.onSurfaceVariant,
                  height: 1.5,
                )),
          ),
        ),
      ),
    );
  }

  Widget _buildTvCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return TvFocusBuilder(
      focusNode: focusNode,
      onTap: onTap,
      builder: (context, focused) {
        final foreground =
            selected ? colors.onSecondaryContainer : colors.onSurface;
        return AnimatedScale(
          scale: focused ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: selected
                  ? colors.secondaryContainer
                  : colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(selected ? 20 : 24),
              border: Border.all(
                color: focused
                    ? colors.primary
                    : selected
                        ? colors.secondary
                        : colors.outlineVariant.withValues(alpha: 0.45),
                width: focused ? 3.5 : 2,
              ),
              boxShadow: focused
                  ? [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.35),
                        blurRadius: 22,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Row(
                children: [
                  Icon(icon, size: 30, color: foreground),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(title,
                                style: theme.textTheme.titleLarge?.copyWith(
                                    color: foreground,
                                    fontWeight: FontWeight.w700)),
                            if (recommended)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: ShapeDecoration(
                                    color: colors.tertiaryContainer,
                                    shape: const StadiumBorder()),
                                child: Text('推荐',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                            color: colors.onTertiaryContainer)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: selected
                                  ? foreground
                                  : colors.onSurfaceVariant,
                              height: 1.5,
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 28,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
