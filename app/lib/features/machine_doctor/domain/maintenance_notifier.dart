/// The notification port for maintenance reminders (PRD: a reminder for the
/// next due service, delivered by local notification — no network exists).
///
/// The service decides *what* is due; an implementation decides *how* the
/// platform shows it. Implementations must never claim a delivery they
/// cannot make: scheduling is queueing, not proof of display.
library;

import 'package:mwp_workshop/data/database/tables.dart';

/// A queued maintenance reminder as the port receives it.
class ReminderTarget {
  const ReminderTarget({
    required this.id,
    required this.machineName,
    required this.scheduleName,
    required this.dueDate,
  });

  final String id;

  /// The machine's display name (already resolved by the caller).
  final String machineName;
  final String scheduleName;
  final DateTime dueDate;
}

abstract interface class MaintenanceNotifierPort {
  /// Prepares the platform channel (idempotent).
  Future<void> ensureReady();

  /// Mirrors [targets] in the platform: one queued reminder per target,
  /// nothing else. Implementations replace their previous queue so a
  /// schedule that disappeared stops reminding.
  Future<void> replaceQueue(List<ReminderTarget> targets);

  /// Cancels a single reminder (schedule completed / cancelled / deleted).
  Future<void> cancel(String scheduleId);

  /// Whether the platform will actually show notifications (m66 blocked
  /// state). True when the platform cannot answer — scheduling still runs.
  Future<bool> notificationsEnabled();

  /// Asks for the notification permission (Android 13+ / iOS). The
  /// schedule rows are never lost on denial — only the delivery.
  Future<void> requestNotificationsPermission();
}
