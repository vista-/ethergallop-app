import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'package:ethergallop/app/status_colors.dart';
import 'package:ethergallop/domain/ipv6_format.dart';

/// Keeps amber actions legible against the button foreground.
Color dashboardAmberActionColor(BuildContext context) =>
    dashboardUsesMaterial(context) &&
        material.Theme.of(context).brightness == Brightness.dark
    ? material.Theme.of(context).colorScheme.tertiary
    : const Color(0xFFB45309);

/// Returns true when the dashboard runs on Android.
bool dashboardUsesMaterial(BuildContext context) =>
    material.Theme.of(context).platform == TargetPlatform.android &&
    context.findAncestorWidgetOfExactType<CupertinoApp>() == null;

/// Returns the muted text color for the current platform.
Color dashboardMutedColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.onSurfaceVariant
    : CupertinoColors.secondaryLabel.resolveFrom(context);

/// Separates address families within a dashboard panel.
Widget dashboardFamilyDivider(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? const material.Divider()
    : material.Divider(
        thickness: 0,
        color: CupertinoColors.separator.resolveFrom(context),
      );

/// Returns the success color for the current platform.
Color dashboardSuccessColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? androidSuccessColor(context)
    : CupertinoColors.systemGreen.resolveFrom(context);

/// Returns the warning color for the current platform.
Color dashboardWarningColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.tertiary
    : CupertinoColors.systemYellow.resolveFrom(context);

/// Returns the error color for the current platform.
Color dashboardErrorColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.error
    : CupertinoColors.systemRed.resolveFrom(context);

/// Returns the action color for the current platform.
Color dashboardActionColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.primary
    : CupertinoColors.activeBlue.resolveFrom(context);

/// Returns the foreground color for a colored action.
Color dashboardActionForegroundColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.onPrimary
    : CupertinoColors.white;

/// Returns the neutral fill color for the current platform.
Color dashboardNeutralFillColor(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.surfaceContainerHighest
    : CupertinoColors.tertiarySystemFill.resolveFrom(context);

/// Returns the dashboard body style for the current platform.
TextStyle dashboardBodyTextStyle(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).textTheme.bodyMedium ?? const TextStyle()
    : CupertinoTheme.of(context).textTheme.textStyle;

/// Returns the dashboard title style for the current platform.
TextStyle dashboardTitleTextStyle(BuildContext context) =>
    dashboardUsesMaterial(context)
    ? material.Theme.of(context).textTheme.titleMedium ?? const TextStyle()
    : CupertinoTheme.of(context).textTheme.navTitleTextStyle;

/// Shows a progress indicator for the current platform.
Widget dashboardProgressIndicator(BuildContext context, {double radius = 10}) =>
    dashboardUsesMaterial(context)
    ? SizedBox.square(
        dimension: radius * 2,
        child: const material.CircularProgressIndicator(strokeWidth: 2),
      )
    : CupertinoActivityIndicator(radius: radius);

/// Shows a dashboard action using the current platform's button style.
class DashboardActionButton extends StatelessWidget {
  /// Creates an action button with [child].
  const DashboardActionButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.filled = false,
    this.color,
    this.padding,
    this.minSize,
  });

  /// Action to run when the button is pressed.
  final VoidCallback? onPressed;

  /// Button content.
  final Widget child;

  /// True when the button has a filled background.
  final bool filled;

  /// Optional button background color.
  final Color? color;

  /// Optional button padding.
  final EdgeInsetsGeometry? padding;

  /// Minimum button height on iOS.
  final double? minSize;

  @override
  Widget build(BuildContext context) {
    if (dashboardUsesMaterial(context)) {
      final style = material.ButtonStyle(
        padding: material.WidgetStatePropertyAll(
          padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        backgroundColor: color == null
            ? null
            : material.WidgetStatePropertyAll(color),
        foregroundColor: color == null
            ? null
            : material.WidgetStatePropertyAll(
                dashboardActionForegroundColor(context),
              ),
      );
      return filled
          ? material.FilledButton(
              onPressed: onPressed,
              style: style,
              child: child,
            )
          : material.TextButton(
              onPressed: onPressed,
              style: style,
              child: child,
            );
    }
    return filled
        ? CupertinoButton.filled(
            onPressed: onPressed,
            padding: padding,
            minimumSize: minSize == null ? null : Size.square(minSize!),
            borderRadius: BorderRadius.zero,
            child: child,
          )
        : CupertinoButton(
            onPressed: onPressed,
            padding: padding,
            minimumSize: minSize == null ? null : Size.square(minSize!),
            borderRadius: color == null ? null : BorderRadius.zero,
            color: color,
            child: child,
          );
  }
}

/// Shows a dashboard section with optional detail and action areas.
class DashboardPanel extends StatelessWidget {
  /// Creates a panel with an optional title, summary, and footer.
  const DashboardPanel({
    super.key,
    this.title,
    this.symbol,
    this.summary,
    this.expanded,
    this.onToggle,
    this.footer,
    this.showChildWhenCollapsed = false,
    required this.child,
  });

  /// Title to show above the panel content.
  final String? title;

  /// SF Symbol name to show beside [title].
  final String? symbol;

  /// Content to show while the panel is closed.
  final Widget? summary;

  /// True when the panel detail is open. Null shows a fixed panel.
  final bool? expanded;

  /// Callback for the panel title and hit regions.
  final VoidCallback? onToggle;

  /// Actions to show below the details.
  final Widget? footer;

  /// Keeps interactive child content visible when the panel is collapsed.
  final bool showChildWhenCollapsed;

  /// Main panel content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final android = dashboardUsesMaterial(context);
    final titleStyle = dashboardTitleTextStyle(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: android
            ? material.Theme.of(context).colorScheme.surfaceContainerLow
            : CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
                context,
              ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null && expanded != null) ...[
                  DashboardActionButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: onToggle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (symbol != null) ...[
                              _DashboardSectionIcon(symbol: symbol!),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                title!,
                                style: titleStyle,
                                textAlign: TextAlign.left,
                              ),
                            ),
                            Icon(
                              android
                                  ? expanded!
                                        ? material.Icons.expand_less
                                        : material.Icons.expand_more
                                  : expanded!
                                  ? CupertinoIcons.chevron_up
                                  : CupertinoIcons.chevron_down,
                              size: 16,
                              color: dashboardMutedColor(context),
                            ),
                          ],
                        ),
                        if (!expanded! && summary != null) ...[
                          const SizedBox(height: 6),
                          summary!,
                        ],
                      ],
                    ),
                  ),
                  if (expanded! || showChildWhenCollapsed) ...[
                    const SizedBox(height: 6),
                    child,
                  ],
                  if (footer != null) ...[const SizedBox(height: 12), footer!],
                ] else if (title != null) ...[
                  Row(
                    children: [
                      if (symbol != null) ...[
                        _DashboardSectionIcon(symbol: symbol!),
                        const SizedBox(width: 8),
                      ],
                      Text(title!, style: titleStyle),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (expanded == null) child,
              ],
            ),
          ),
          if (onToggle != null) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 18,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              top: 18,
              left: 0,
              width: 18,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              top: 18,
              right: 0,
              width: 18,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DashboardSectionIcon extends StatelessWidget {
  const _DashboardSectionIcon({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    if (!dashboardUsesMaterial(context)) {
      return CNIcon(
        symbol: CNSymbol(symbol),
        size: 18,
        color: dashboardMutedColor(context),
      );
    }
    final icon = switch (symbol) {
      'network' => material.Icons.network_check,
      'gauge.open.with.lines.needle.67percent.and.arrowtriangle' =>
        material.Icons.speed,
      'rectangle.connected.to.line.below' => material.Icons.lan,
      _ => material.Icons.info_outline,
    };
    return Icon(
      icon,
      size: 18,
      color: material.Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// Aligns a dashboard label with its value.
class DashboardDataRow extends StatelessWidget {
  /// Creates a row that shows [label] and [value].
  const DashboardDataRow({
    super.key,
    required this.label,
    required this.value,
    this.isHeading = false,
    this.keepValueTogether = false,
    this.ipv6Address = false,
    this.valueColor,
  });

  /// Label to show at the start of the row.
  final String label;

  /// Value to align at the end of the row.
  final String value;

  /// Use the primary text color for a section heading.
  final bool isHeading;

  /// Move the value below its label before wrapping it.
  final bool keepValueTogether;

  /// Use smaller type for IPv6 literals in address fields.
  final bool ipv6Address;

  /// Optional color for [value].
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = dashboardBodyTextStyle(context);
    final title = Text(
      label,
      style: isHeading
          ? style.copyWith(fontWeight: FontWeight.w600)
          : style.copyWith(color: dashboardMutedColor(context)),
    );
    final isIpv6 = ipv6Address && value.contains(':');
    final detail = Text(
      value,
      textAlign: TextAlign.right,
      style: style.copyWith(
        color: valueColor,
        fontSize: isIpv6 ? (style.fontSize ?? 14) - 1 : null,
      ),
    );
    const gap = 12.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: keepValueTogether || ipv6Address
          ? LayoutBuilder(
              builder: (context, constraints) {
                double width(Text text) => TextPainter.computeWidth(
                  text: TextSpan(text: text.data, style: text.style),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                );
                if (width(title) + gap + width(detail) > constraints.maxWidth) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      if (isIpv6) const SizedBox(height: 4),
                      detail,
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [title, detail],
                );
              },
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: title),
                const SizedBox(width: gap),
                Expanded(flex: 6, child: detail),
              ],
            ),
    );
  }
}

/// Clips a dashboard button to the app panel shape.
class DashboardButtonClip extends StatelessWidget {
  /// Creates a clipped button with [child].
  const DashboardButtonClip({super.key, required this.child});

  /// Button content to clip.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(
      shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: child,
  );
}

/// Shows muted text when dashboard details are empty.
class DashboardEmptyDetail extends StatelessWidget {
  /// Creates an empty detail message with [text].
  const DashboardEmptyDetail({super.key, required this.text});

  /// Message to show.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: dashboardBodyTextStyle(context)
            .copyWith(color: dashboardMutedColor(context)),
      ),
    );
  }
}

/// Formats a report value for dashboard display.
String dashboardText(dynamic value) {
  if (value == null || value == '') return '—';
  return formatIpv6Literal(value.toString());
}

/// Formats seconds as a short dashboard duration.
String dashboardDuration(dynamic value) {
  if (value is! num || value < 0) return '—';
  final seconds = value.round();
  if (seconds >= 3600) {
    return '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
  }
  if (seconds >= 60) return '${seconds ~/ 60}m ${seconds % 60}s';
  return '$seconds s';
}
