/// Local-notification implementation of [MaintenanceNotifierPort] using
/// flutter_local_notifications (Phase 07 dependency).
///
/// Scheduling model (see docs/phase-07/design-notes.md):
///   * one stable platform id per schedule (its hashCode) so re-queueing
///     replaces rather than duplicates;
///   * reminders are queued for 09:00 local time — inexact scheduling
///     (AndroidScheduleMode.inexactAllowWhileIdle): no exact-alarm
///     permission is claimed or needed, and the exact second is not
///     promised to the user;
///   * an overdue schedule catches up at the next 09:00 slot;
///   * replaceQueue cancels everything it previously owned first.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:mwp_workshop/features/machine_doctor/domain/maintenance_notifier.dart';

class FlutterMaintenanceNotifier implements MaintenanceNotifierPort {
  FlutterMaintenanceNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;
  final Set<int> _queuedIds = <int>{};

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'maintenance_reminders',
      'Maintenance reminders',
      channelDescription: 'Next-due service reminders for machines',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static int _idFor(String scheduleId) => scheduleId.hashCode;

  @override
  Future<void> ensureReady() async {
    if (_ready) {
      return;
    }
    tzdata.initializeTimeZones();
    try {
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } on Object {
      // Without a resolvable IANA zone the plugin keeps its default;
      // scheduling still works, the slot stays the local wall-clock the
      // platform reports.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _ready = true;
  }

  /// The 09:00 local slot for [due]: the due day's own 09:00 when it has
  /// not passed, otherwise the next 09:00 occurrence (overdue catch-up).
  tz.TZDateTime _slotFor(DateTime due, tz.TZDateTime now) {
    final tz.TZDateTime dueSlot =
        tz.TZDateTime(tz.local, due.year, due.month, due.day, 9);
    if (dueSlot.isAfter(now)) {
      return dueSlot;
    }
    tz.TZDateTime next =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, 9);
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  @override
  Future<void> replaceQueue(List<ReminderTarget> targets) async {
    await ensureReady();
    // Drop everything this port owns, then queue exactly the targets —
    // a schedule that vanished from the rows stops reminding.
    for (final int id in _queuedIds) {
      await _plugin.cancel(id: id);
    }
    _queuedIds.clear();
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    for (final ReminderTarget target in targets) {
      final int id = _idFor(target.id);
      await _plugin.zonedSchedule(
        id: id,
        title: 'Service due: ${target.scheduleName}',
        body: '${target.machineName} — ${_formatDate(target.dueDate)}',
        scheduledDate: _slotFor(target.dueDate, now),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'machine-doctor:schedule:${target.id}',
      );
      _queuedIds.add(id);
    }
  }

  @override
  Future<void> cancel(String scheduleId) async {
    if (!_ready) {
      return;
    }
    final int id = _idFor(scheduleId);
    await _plugin.cancel(id: id);
    _queuedIds.remove(id);
  }

  @override
  Future<bool> notificationsEnabled() async {
    try {
      final AndroidFlutterLocalNotificationsPlugin? android =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.areNotificationsEnabled() ?? true;
      }
      return true;
    } on Object {
      // Platform channel unavailable (tests, desktop): report enabled so
      // the UI does not claim a block that was never observed.
      return true;
    }
  }

  @override
  Future<void> requestNotificationsPermission() async {
    try {
      final AndroidFlutterLocalNotificationsPlugin? android =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } on Object {
      // Nothing to request — the schedule rows are unaffected either way.
    }
  }

  static String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
