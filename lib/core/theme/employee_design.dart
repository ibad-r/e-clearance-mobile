import 'package:flutter/material.dart';

/// Exact color tokens from the Figma Make E-Clearance prototype (`index.css`),
/// supporting both Light and Dark themes.
class EmployeePalette {
  const EmployeePalette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.sub,
    required this.line,
    required this.primary,
    required this.primaryInk,
    required this.primarySoft,
    required this.ok,
    required this.okSoft,
    required this.bad,
    required this.badSoft,
    required this.warn,
    required this.warnSoft,
    required this.lock,
    required this.lockSoft,
    required this.shadowColor,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color ink;
  final Color sub;
  final Color line;
  final Color primary;
  final Color primaryInk;
  final Color primarySoft;
  final Color ok;
  final Color okSoft;
  final Color bad;
  final Color badSoft;
  final Color warn;
  final Color warnSoft;
  final Color lock;
  final Color lockSoft;
  final Color shadowColor;

  static const light = EmployeePalette(
    bg: Color(0xFFF4F7FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF8FAFD),
    ink: Color(0xFF0F1B33),
    sub: Color(0xFF566176),
    line: Color(0xFFE3E8F0),
    primary: Color(0xFF2B5FD9),
    primaryInk: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFEAF0FE),
    ok: Color(0xFF15803D),
    okSoft: Color(0xFFE7F6EC),
    bad: Color(0xFFC62828),
    badSoft: Color(0xFFFDECEC),
    warn: Color(0xFFA64B00),
    warnSoft: Color(0xFFFEF3DC),
    lock: Color(0xFF6B7587),
    lockSoft: Color(0xFFEEF1F5),
    shadowColor: Color(0x0D0F1B33),
  );

  static const dark = EmployeePalette(
    bg: Color(0xFF0F141C),
    surface: Color(0xFF171E29),
    surface2: Color(0xFF1B2331),
    ink: Color(0xFFE8EDF5),
    sub: Color(0xFF9AA6B8),
    line: Color(0xFF273144),
    primary: Color(0xFF6B96FF),
    primaryInk: Color(0xFF0B1220),
    primarySoft: Color(0xFF1B2A4D),
    ok: Color(0xFF4ADE80),
    okSoft: Color(0xFF12301F),
    bad: Color(0xFFF87171),
    badSoft: Color(0xFF3A1B1E),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF35290F),
    lock: Color(0xFF8B96A8),
    lockSoft: Color(0xFF222B38),
    shadowColor: Color(0x4D000000),
  );

  static EmployeePalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  List<BoxShadow> get cardShadow => [
    BoxShadow(color: shadowColor, blurRadius: 16, offset: const Offset(0, 4)),
  ];
}

const String kMonoFont = 'JetBrains Mono';
const String kSansFont = 'Plus Jakarta Sans';

/// Smooth slide + fade route matching the Figma prototype transitions.
Route<T> employeeSlideRoute<T>(
  WidgetBuilder builder, {
  RouteSettings? settings,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Subtle rise-in animation matching Figma's `.rise` keyframe (0.3s ease-out).
class EmployeeRiseIn extends StatelessWidget {
  const EmployeeRiseIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Shield-check brand mark matching Figma's `<Logo />`.
class EmployeeLogo extends StatelessWidget {
  const EmployeeLogo({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: p.cardShadow,
      ),
      child: Icon(
        Icons.verified_user_outlined,
        size: size * 0.54,
        color: p.primaryInk,
      ),
    );
  }
}

/// Surface card with 16px radius, 1px hairline border, and soft card shadow.
class EmployeeCard extends StatelessWidget {
  const EmployeeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.backgroundColor,
    this.radius = 16,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? p.line),
        boxShadow: p.cardShadow,
      ),
      child: child,
    );
  }
}

enum CalloutTone { info, ok, bad, warn }

/// Tinted callout banner matching Figma's `<Callout />`.
class EmployeeCallout extends StatelessWidget {
  const EmployeeCallout({
    super.key,
    required this.tone,
    required this.child,
    this.icon,
  });

  final CalloutTone tone;
  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final (bg, fg, border, defaultIcon) = switch (tone) {
      CalloutTone.ok => (
        p.okSoft,
        p.ok,
        p.ok.withValues(alpha: 0.30),
        Icons.check_circle_outline,
      ),
      CalloutTone.bad => (
        p.badSoft,
        p.bad,
        p.bad.withValues(alpha: 0.30),
        Icons.warning_amber_rounded,
      ),
      CalloutTone.warn => (
        p.warnSoft,
        p.warn,
        p.warn.withValues(alpha: 0.30),
        Icons.hourglass_empty_rounded,
      ),
      CalloutTone.info => (
        p.primarySoft,
        p.primary,
        p.primary.withValues(alpha: 0.25),
        Icons.info_outline,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon ?? defaultIcon, size: 18, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DefaultTextStyle(
              style: TextStyle(
                fontFamily: kSansFont,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: fg,
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

enum EmployeeButtonVariant { primary, secondary, danger, ghost }

/// Press-animated button matching Figma's `<Button />` (`active:scale-[0.97]`).
class EmployeeButton extends StatefulWidget {
  const EmployeeButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = EmployeeButtonVariant.primary,
    this.loading = false,
    this.loadingLabel,
    this.icon,
    this.trailingIcon,
    this.height = 52,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final EmployeeButtonVariant variant;
  final bool loading;
  final String? loadingLabel;
  final IconData? icon;
  final IconData? trailingIcon;
  final double height;
  final bool fullWidth;

  @override
  State<EmployeeButton> createState() => _EmployeeButtonState();
}

class _EmployeeButtonState extends State<EmployeeButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final callback = widget.loading ? null : widget.onPressed;
    final disabled = callback == null;

    final (bg, fg, border) = switch (widget.variant) {
      EmployeeButtonVariant.primary => (p.primary, p.primaryInk, null),
      EmployeeButtonVariant.secondary => (p.surface, p.ink, p.line),
      EmployeeButtonVariant.danger => (p.bad, Colors.white, null),
      EmployeeButtonVariant.ghost => (Colors.transparent, p.primary, null),
    };

    final child = Row(
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.loading && widget.loadingLabel != null
                ? widget.loadingLabel!
                : widget.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: kSansFont,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
        if (!widget.loading && widget.trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(widget.trailingIcon, size: 18, color: fg),
        ],
      ],
    );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: border == null ? BorderSide.none : BorderSide(color: border),
    );

    return Listener(
      onPointerDown: disabled ? null : (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: SizedBox(
          width: widget.fullWidth ? double.infinity : null,
          height: widget.height,
          child: Opacity(
            opacity: disabled && !widget.loading ? 0.45 : 1.0,
            child: Material(
              color: bg,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: callback,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uppercase section kicker or bold section title matching Figma `<H />`.
class EmployeeSectionTitle extends StatelessWidget {
  const EmployeeSectionTitle(this.text, {super.key, this.uppercase = false});

  final String text;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Padding(
      padding: EdgeInsets.only(top: uppercase ? 4 : 20, bottom: 10),
      child: Text(
        uppercase ? text.toUpperCase() : text,
        style: uppercase
            ? TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: p.sub,
              )
            : TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
      ),
    );
  }
}

/// Animated active halo ring used on `CHECKING` timeline nodes (matches `.pdot`).
/// Uses a bounded animation so accessibility and `pumpAndSettle` behave cleanly.
class EmployeePulsingNode extends StatelessWidget {
  const EmployeePulsingNode({
    super.key,
    required this.color,
    required this.child,
  });

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.9, end: 1.18),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, scale, nodeChild) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.scale(
            scale: scale,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: 0.30),
                  width: 2,
                ),
              ),
            ),
          ),
          nodeChild!,
        ],
      ),
      child: child,
    );
  }
}

/// Reusable detail key-value card matching Figma's divided info cards.
class EmployeeInfoRowsCard extends StatelessWidget {
  const EmployeeInfoRowsCard({super.key, required this.rows});

  final List<(String, Widget)> rows;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return EmployeeCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      rows[i].$1,
                      style: TextStyle(fontSize: 13.5, color: p.sub),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Flexible(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: rows[i].$2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
