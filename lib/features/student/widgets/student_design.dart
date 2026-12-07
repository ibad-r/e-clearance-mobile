import 'package:flutter/material.dart';

const studentInk = Color(0xff0f1b33);
const studentPrimary = Color(0xff2b5fd9);
const studentMuted = Color(0xff566176);
const studentSurface = Color(0xfff8fafd);

ThemeData studentPreviewTheme(ThemeData base, {Brightness? brightness}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: studentPrimary,
    brightness: brightness ?? base.brightness,
    primary: studentPrimary,
  );
  final dark = scheme.brightness == Brightness.dark;
  final colors = dark
      ? scheme
      : scheme.copyWith(
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: studentInk,
          onSurfaceVariant: studentMuted,
          outlineVariant: const Color(0xffe2e8f0),
          primaryContainer: const Color(0xffeaf0fd),
        );
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Plus Jakarta Sans',
    scaffoldBackgroundColor: dark ? colors.surface : const Color(0xfff4f7fb),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 15),
      disabledBorder: border(colors.outlineVariant),
      enabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary),
      errorBorder: border(colors.error),
      focusedErrorBorder: border(colors.error),
    ),
  );
}

Route<T> studentSlideRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
  pageBuilder: (context, animation, secondary) => builder(context),
  transitionDuration: const Duration(milliseconds: 240),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  transitionsBuilder: (context, animation, secondary, child) {
    final movement = Tween(begin: const Offset(1, 0), end: Offset.zero);
    return SlideTransition(
      position: animation
          .drive(CurveTween(curve: Curves.easeOutCubic))
          .drive(movement),
      child: child,
    );
  },
);

class StudentButton extends StatefulWidget {
  const StudentButton(
    this.label, {
    super.key,
    this.onPressed,
    this.outlined = false,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final bool loading;
  final IconData? icon;

  @override
  State<StudentButton> createState() => _StudentButtonState();
}

class _StudentButtonState extends State<StudentButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final callback = widget.loading ? null : widget.onPressed;
    final content = Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        if (widget.loading)
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (widget.icon case final icon?)
          Icon(icon, size: 19),
        Text(widget.label, textAlign: TextAlign.center),
      ],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const text = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    return Listener(
      onPointerDown: callback == null
          ? null
          : (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? .97 : 1,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(
          width: double.infinity,
          child: widget.outlined
              ? OutlinedButton(
                  onPressed: callback,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: colors.brightness == Brightness.light
                        ? studentSurface
                        : colors.surface,
                    foregroundColor: colors.onSurface,
                    side: BorderSide(color: colors.outlineVariant),
                    shape: shape,
                    textStyle: text,
                  ),
                  child: content,
                )
              : FilledButton(
                  onPressed: callback,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    disabledBackgroundColor: widget.loading
                        ? colors.primary
                        : null,
                    disabledForegroundColor: widget.loading
                        ? colors.onPrimary
                        : null,
                    shape: shape,
                    textStyle: text,
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}

class StudentFieldLabel extends StatelessWidget {
  const StudentFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
  );
}

class StudentHeading extends StatelessWidget {
  const StudentHeading(this.title, {super.key, this.subtitle, this.size = 28});

  final String title;
  final String? subtitle;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800),
      ),
      if (subtitle case final text?) ...[
        const SizedBox(height: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ],
  );
}

class StudentDemoNote extends StatelessWidget {
  const StudentDemoNote(
    this.text, {
    super.key,
    this.action,
    this.onPressed,
    this.icon,
  });

  final String text;
  final String? action;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
        color: colors.primaryContainer,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: colors.primary),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: colors.primary, fontSize: 13),
                ),
              ),
            ],
          ),
          if (action case final label?)
            TextButton(onPressed: onPressed, child: Text(label)),
        ],
      ),
    );
  }
}
