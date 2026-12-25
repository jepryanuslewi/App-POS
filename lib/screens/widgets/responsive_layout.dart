import 'package:flutter/material.dart';

/// Shared responsive breakpoints and layout helpers for
/// Android, iPhone (iOS), Tablet, and Desktop/Web.
class Responsive {
  Responsive._();

  static const double compactPhoneMax = 380;
  static const double mobileMax = 599;
  static const double tabletMin = 600;
  static const double desktopMin = 1024;
  static const double wideDesktopMin = 1360;

  static bool isCompactPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactPhoneMax;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tabletMin;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= tabletMin && width < desktopMin;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopMin;

  static double horizontalPadding(double width) {
    if (width >= wideDesktopMin) return 32;
    if (width >= desktopMin) return 28;
    if (width >= tabletMin) return 24;
    return 16;
  }

  /// Returns an appropriate column count for card grids based on available width.
  static int gridColumns(
    double width, {
    required double minItemWidth,
    int minColumns = 1,
    int maxColumns = 6,
  }) {
    final count = (width / minItemWidth).floor();
    return count.clamp(minColumns, maxColumns);
  }
}

/// Shared visual tokens matching the Geprek Brother brand theme.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFFE84A1B);
  static const Color secondary = Color(0xFF0F3D4C);
  static const Color surfaceBg = Color(0xFFFAF7F5);
  static const Color border = Color(0xFFEDE7E3);
  static const Color foreground = Color(0xFF18181B);
}

/// Centers content horizontally with a maximum width so wide desktop monitors
/// stay balanced and readable.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = 1200,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Formats an integer amount into Indonesian Rupiah string (e.g., `Rp 25.000`).
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final s = amount.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${isNegative ? '-' : ''}Rp ${buf.toString()}';
}

Future<T?> showResponsiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double dialogMaxWidth = 520,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= Responsive.tabletMin) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) {
        final maxHeight = MediaQuery.sizeOf(dialogContext).height * 0.88;
        return Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogMaxWidth,
              maxHeight: maxHeight,
            ),
            child: builder(dialogContext),
          ),
        );
      },
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: builder,
  );
}
