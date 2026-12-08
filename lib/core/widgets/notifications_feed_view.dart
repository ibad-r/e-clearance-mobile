import 'package:flutter/material.dart';

import '../date_format.dart';
import '../theme/employee_design.dart';
import '../../data/notifications_repository.dart';

/// Reusable persistent in-app notification feed widget backed by a role-scoped
/// [NotificationFeedController]. Used by both Employee and Student modules
/// without sharing state across roles.
class NotificationsFeedView extends StatefulWidget {
  const NotificationsFeedView({
    super.key,
    required this.controller,
    this.onNotificationTap,
  });

  final NotificationFeedController controller;
  final void Function(NotificationItem item)? onNotificationTap;

  @override
  State<NotificationsFeedView> createState() => _NotificationsFeedViewState();
}

class _NotificationsFeedViewState extends State<NotificationsFeedView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        return RefreshIndicator(
          onRefresh: () => ctrl.refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              // All / Unread filter pill matching Figma
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.lockSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _FilterPill(
                        label: 'All',
                        selected: !ctrl.unreadOnly,
                        onTap: () => ctrl.setUnreadOnly(false),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _FilterPill(
                        label: 'Unread (${ctrl.unreadCount})',
                        selected: ctrl.unreadOnly,
                        onTap: () => ctrl.setUnreadOnly(true),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (ctrl.loading && !ctrl.loadedOnce)
                const Padding(
                  padding: EdgeInsets.only(top: 64),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                if (ctrl.loading) ...[
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 12),
                ],
                if (ctrl.error != null) ...[
                  EmployeeCallout(
                    tone: CalloutTone.bad,
                    child: Row(
                      children: [
                        Expanded(child: Text(ctrl.error!)),
                        TextButton(
                          onPressed: () => ctrl.refresh(),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (ctrl.items.isEmpty && ctrl.error == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
                    child: Column(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: p.lockSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            size: 36,
                            color: p.lock,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          ctrl.unreadOnly
                              ? "You're all caught up"
                              : 'No notifications yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Updates about your clearance will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: p.sub),
                        ),
                      ],
                    ),
                  )
                else ...[
                  for (final item in ctrl.items) ...[
                    _NotificationRow(
                      item: item,
                      onTap: () async {
                        if (item.isUnread) {
                          await ctrl.markRead(item.id);
                        }
                        widget.onNotificationTap?.call(item);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (ctrl.hasMore) ...[
                    const SizedBox(height: 6),
                    EmployeeButton(
                      label: 'Load more',
                      loadingLabel: 'Loading…',
                      variant: EmployeeButtonVariant.secondary,
                      height: 46,
                      loading: ctrl.loadingMore,
                      onPressed: ctrl.loadMore,
                    ),
                  ],
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected ? p.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? p.ink : p.sub,
          ),
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onTap});

  final NotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final (iconBg, iconFg, icon) = switch (item.type) {
      'ACTION_REQUIRED' => (p.badSoft, p.bad, Icons.warning_amber_rounded),
      'CLEARED' => (p.okSoft, p.ok, Icons.check_rounded),
      'COMPLETED' => (p.okSoft, p.ok, Icons.celebration_rounded),
      'CERTIFICATE_ISSUED' => (
        p.okSoft,
        p.ok,
        Icons.workspace_premium_outlined,
      ),
      _ => (p.primarySoft, p.primary, Icons.schedule),
    };

    return Material(
      color: item.isUnread ? p.primarySoft.withValues(alpha: 0.45) : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.isUnread ? p.primary.withValues(alpha: 0.3) : p.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: iconFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ),
                        if (item.isUnread)
                          Container(
                            margin: const EdgeInsets.only(top: 5, left: 8),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: p.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: p.sub,
                      ),
                    ),
                    if (item.createdAt != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        formatDateTime(item.createdAt!),
                        style: TextStyle(fontSize: 12, color: p.sub),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
