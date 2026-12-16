/// Maintenance reminder policy (Phase 07, m66) — pure date math and the
/// notification rules, separated from any platform channel so the schedule
/// logic is testable without a plugin.
///
/// Rules locked in the design notes:
///  * due status comes from the persisted schedule only — never estimated,
///    never "about right";
///  * one notification per schedule per **local calendar day** (dedup);
///  * recurring items advance from their due date by the interval, so a
///    completion recorded late does not silently skip the next window;
///  * fire time is 09:00 local on the due date (inexact scheduling — no
///    exact-alarm privilege is ever requested).
library;

/// Schedule shape as the policy sees it (mirrors the `maintenance_schedules`
/// row fields the policy depends on).
enum ScheduleKind { once, recurring }

enum ScheduleStatus { pending, completed, cancelled }

/// Where a schedule stands relative to `now`.
enum DueState { overdue, dueToday, upcoming, future, completed, cancelled }

/// A due date lands on a calendar day; comparisons are local-date only.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Due state for a schedule. `upcoming` = within [soonDays] (default 7).
DueState dueStateFor({
  required DateTime dueDate,
  required ScheduleStatus status,
  required DateTime now,
  int soonDays = 7,
}) {
  if (status == ScheduleStatus.completed) return DueState.completed;
  if (status == ScheduleStatus.cancelled) return DueState.cancelled;
  final DateTime due = dateOnly(dueDate);
  final DateTime today = dateOnly(now);
  if (due.isBefore(today)) return DueState.overdue;
  if (due.isAtSameMomentAs(today)) return DueState.dueToday;
  final DateTime soon = today.add(Duration(days: soonDays));
  if (due.isBefore(soon)) return DueState.upcoming;
  return DueState.future;
}

/// Next due date after completing a recurring schedule: the *original due
/// date* plus whole intervals until it is in the future — a late completion
/// never drifts the cadence forward by one extra interval, and a schedule
/// completed on time lands on the next interval exactly.
DateTime nextDueFrom({
  required DateTime dueDate,
  required ScheduleKind kind,
  required int? intervalDays,
  required DateTime completedOn,
}) {
  if (kind == ScheduleKind.once || intervalDays == null || intervalDays <= 0) {
    return dateOnly(completedOn);
  }
  DateTime next = dateOnly(dueDate);
  final DateTime today = dateOnly(completedOn);
  while (!next.isAfter(today)) {
    next = next.add(Duration(days: intervalDays));
  }
  return next;
}

/// Should a notification fire for `now`? Dedup key = schedule id + local
/// day: the caller persists `lastNotifiedDate` before/after showing.
bool shouldNotify({
  required DateTime dueDate,
  required ScheduleStatus status,
  required bool notifyEnabled,
  required DateTime? lastNotifiedDate,
  required DateTime now,
}) {
  if (status != ScheduleStatus.pending || !notifyEnabled) return false;
  final DateTime due = dateOnly(dueDate);
  final DateTime today = dateOnly(now);
  if (due.isAfter(today)) return false; // not due yet — scheduling only
  if (lastNotifiedDate != null && dateOnly(lastNotifiedDate) == today) {
    return false; // already told the user today — no spam
  }
  return true;
}

/// 09:00 local on the due date — the inexact fire time.
DateTime fireTimeFor(DateTime dueDate) =>
    DateTime(dueDate.year, dueDate.month, dueDate.day, 9, 0);

/// Deterministic notification id from the schedule's stable id (31-bit
/// positive, stable across launches and devices for the same string).
int notificationIdFor(String scheduleId) {
  // FNV-1a 32-bit — tiny, dependency-free, deterministic.
  int hash = 0x811c9dc5;
  for (final int unit in scheduleId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

/// One pending schedule as reconciliation sees it (app start / after
/// reboot / after a timezone change: cancel + re-arm from stored dates).
class PendingReminder {
  const PendingReminder({
    required this.scheduleId,
    required this.title,
    required this.machineName,
    required this.dueDate,
    required this.notifyEnabled,
    this.lastNotifiedDate,
  });

  final String scheduleId;
  final String title;
  final String machineName;
  final DateTime dueDate;
  final bool notifyEnabled;
  final DateTime? lastNotifiedDate;
}

/// The reconciliation plan for one pending reminder — what the adapter
/// should do right now. Pure, so tests assert the plan without a plugin.
enum ReminderAction { showNow, scheduleAtDue, none }

ReminderAction planFor({
  required PendingReminder reminder,
  required DateTime now,
}) {
  if (!reminder.notifyEnabled) return ReminderAction.none;
  if (shouldNotify(
    dueDate: reminder.dueDate,
    status: ScheduleStatus.pending,
    notifyEnabled: reminder.notifyEnabled,
    lastNotifiedDate: reminder.lastNotifiedDate,
    now: now,
  )) {
    return ReminderAction.showNow;
  }
  if (dateOnly(reminder.dueDate).isAfter(dateOnly(now))) {
    return ReminderAction.scheduleAtDue;
  }
  return ReminderAction.none; // already shown today, or one-time satisfied
}
