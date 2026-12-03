import 'package:material_ui/material_ui.dart';

/// Native responsive layout helper with zero third-party sizing dependencies.
///
/// Breakpoints:
/// - Compact mobile: `< 600dp` width (full width with horizontal padding).
/// - Tablet / desktop: `>= 600dp` width (centered max-width container of `720dp`).
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.child,
    this.maxWidth = 720.0,
    this.compactHorizontalPadding = 0.0,
    this.wideHorizontalPadding = 16.0,
  });

  final Widget child;
  final double maxWidth;
  final double compactHorizontalPadding;
  final double wideHorizontalPadding;

  static const double tabletBreakpoint = 600.0;

  static bool isWide(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= tabletBreakpoint;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool wide = constraints.maxWidth >= tabletBreakpoint;
        if (!wide) {
          if (compactHorizontalPadding == 0) {
            return child;
          }
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: compactHorizontalPadding),
            child: child,
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: wideHorizontalPadding),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
