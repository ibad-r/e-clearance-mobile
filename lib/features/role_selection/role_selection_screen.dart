import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/routes.dart';
import '../../core/theme/app_theme.dart';

enum _SelectedPortal { student, employee }

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  final _pageController = PageController();
  int _pageIndex = 0;
  _SelectedPortal _selected = _SelectedPortal.student;
  Timer? _autoSlide;

  static const _slides = [
    (
      icon: Icons.verified_user_rounded,
      color: Color(0xFF2563EB),
      title: 'Welcome to E-Clearance',
      subtitle:
          'Complete your university clearance digitally from your phone.',
    ),
    (
      icon: Icons.track_changes_rounded,
      color: Color(0xFF0F766E),
      title: 'Live Department Tracking',
      subtitle:
          'See every department status in real time without visiting offices desk by desk.',
    ),
    (
      icon: Icons.workspace_premium_rounded,
      color: Color(0xFF4F46E5),
      title: 'Verified PDF Certificate',
      subtitle:
          'Once cleared, download and share your official clearance certificate in one tap.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final isTest = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    if (!isTest) {
      _autoSlide = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted || !_pageController.hasClients) return;
        final next = (_pageIndex + 1) % _slides.length;
        _pageController.animateToPage(
          next,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  void dispose() {
    _autoSlide?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _continue() {
    final route = _selected == _SelectedPortal.student
        ? AppRoutes.studentLogin
        : AppRoutes.login;
    Navigator.pushNamed(context, route);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0B1120)
          : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              children: [
                // Top brand bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'E-CLEARANCE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

                // Swipeable mobile welcome carousel
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _pageIndex = i),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return LayoutBuilder(
                        builder: (context, box) {
                          final compact = box.maxHeight < 260;
                          final outerSize = compact ? 84.0 : 116.0;
                          final innerSize = compact ? 60.0 : 82.0;
                          final iconSize = compact ? 30.0 : 40.0;
                          return SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 8,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: box.maxHeight - 16,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Layered soft mobile emblem
                                  Container(
                                    width: outerSize,
                                    height: outerSize,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: slide.color.withValues(
                                        alpha: isDark ? 0.16 : 0.09,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Container(
                                      width: innerSize,
                                      height: innerSize,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            slide.color,
                                            slide.color.withValues(alpha: 0.78),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: slide.color.withValues(
                                              alpha: 0.32,
                                            ),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        slide.icon,
                                        color: Colors.white,
                                        size: iconSize,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: compact ? 14 : 22),
                                  Text(
                                    slide.title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: compact ? 20 : 24,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                      height: 1.2,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    slide.subtitle,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: compact ? 13 : 14,
                                      height: 1.45,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

                // Carousel dot indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (i) {
                    final active = i == _pageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 24 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active
                            ? AppTheme.primary
                            : cs.outlineVariant.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),

                // Bottom mobile sheet for "Who are you?"
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                    boxShadow: isDark
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 28,
                              offset: Offset(0, -6),
                            ),
                          ],
                    border: Border(
                      top: BorderSide(
                        color: cs.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Subtle grab handle
                      Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: cs.outlineVariant,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Who are you?',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Choose your role to continue',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Side-by-side native mobile role selector tiles
                      Row(
                        children: [
                          Expanded(
                            child: _RoleChoiceChip(
                              icon: Icons.school_rounded,
                              label: 'Student',
                              caption: '5 Departments',
                              selected: _selected == _SelectedPortal.student,
                              onTap: () => setState(
                                () => _selected = _SelectedPortal.student,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _RoleChoiceChip(
                              icon: Icons.badge_rounded,
                              label: 'Employee',
                              caption: '14 Areas',
                              selected: _selected == _SelectedPortal.employee,
                              onTap: () => setState(
                                () => _selected = _SelectedPortal.employee,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Full-width thumb-friendly Continue CTA
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: _continue,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _selected == _SelectedPortal.student
                                    ? 'Continue as Student'
                                    : 'Continue as Employee',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 19),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChoiceChip extends StatelessWidget {
  const _RoleChoiceChip({
    required this.icon,
    required this.label,
    required this.caption,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String caption;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withValues(alpha: isDark ? 0.22 : 0.08)
              : cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: selected ? 1 : 0,
                child: const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: AppTheme.primary,
                ),
              ),
            ),
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.primary
                    : cs.outlineVariant.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 24,
                color: selected ? Colors.white : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: selected ? AppTheme.primary : cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
