import 'package:flutter/cupertino.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'ipv6_format.dart';

/// Shows a dashboard section with optional detail and action areas.
class DashboardPanel extends StatelessWidget {
  /// Creates a panel with an optional title, summary, and footer.
  const DashboardPanel({
    this.title,
    this.symbol,
    this.summary,
    this.expanded,
    this.onToggle,
    this.footer,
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

  /// Main panel content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = CupertinoTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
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
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: onToggle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (symbol != null) ...[
                              CNIcon(
                                symbol: CNSymbol(symbol!),
                                size: 18,
                                color: CupertinoColors.secondaryLabel
                                    .resolveFrom(context),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                title!,
                                style: colors.textTheme.navTitleTextStyle,
                                textAlign: TextAlign.left,
                              ),
                            ),
                            Icon(
                              expanded!
                                  ? CupertinoIcons.chevron_up
                                  : CupertinoIcons.chevron_down,
                              size: 16,
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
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
                  if (expanded!) ...[const SizedBox(height: 6), child],
                  if (footer != null) ...[const SizedBox(height: 12), footer!],
                ] else if (title != null) ...[
                  Row(
                    children: [
                      if (symbol != null) ...[
                        CNIcon(
                          symbol: CNSymbol(symbol!),
                          size: 18,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(title!, style: colors.textTheme.navTitleTextStyle),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (expanded == null) child,
              ],
            ),
          ),
          if (expanded != null && onToggle != null) ...[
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

/// Aligns a dashboard label with its value.
class DashboardDataRow extends StatelessWidget {
  /// Creates a row that shows [label] and [value].
  const DashboardDataRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  /// Label to show at the start of the row.
  final String label;

  /// Value to align at the end of the row.
  final String value;

  /// Optional color for [value].
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: style.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clips a dashboard button to the app panel shape.
class DashboardButtonClip extends StatelessWidget {
  /// Creates a clipped button with [child].
  const DashboardButtonClip({required this.child});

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
  const DashboardEmptyDetail({required this.text});

  /// Message to show.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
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
