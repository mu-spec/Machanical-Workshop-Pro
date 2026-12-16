/// Domain model for a project, decoupled from the Drift row so the UI and
/// future phases never depend on generated database types.
library;

import 'package:flutter/foundation.dart';

@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.jobNumber,
    this.customerId,
    this.status = 'draft',
    this.priority = 'normal',
    this.dueDate,
    this.notes = '',
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Phase 06 workspace metadata — all optional/defaulted so callers that
  // only ever read `name` keep compiling and old rows read as before.
  final String? jobNumber;
  final String? customerId;

  /// draft | active | on-hold | completed | cancelled.
  final String status;

  /// low | normal | high | urgent.
  final String priority;
  final DateTime? dueDate;
  final String notes;

  /// Non-null when archived (soft-deleted). The dashboard excludes these;
  /// reopen clears it.
  final DateTime? deletedAt;

  bool get isArchived => deletedAt != null;

  Project copyWith({
    String? name,
    String? jobNumber,
    bool clearJobNumber = false,
    String? customerId,
    bool clearCustomer = false,
    String? status,
    String? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? notes,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? updatedAt,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      jobNumber: clearJobNumber ? null : (jobNumber ?? this.jobNumber),
      customerId: clearCustomer ? null : (customerId ?? this.customerId),
      status: status ?? this.status,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      notes: notes ?? this.notes,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.name == name &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.jobNumber == jobNumber &&
      other.customerId == customerId &&
      other.status == status &&
      other.priority == priority &&
      other.dueDate == dueDate &&
      other.notes == notes &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        createdAt,
        updatedAt,
        jobNumber,
        customerId,
        status,
        priority,
        dueDate,
        notes,
        deletedAt,
      );
}
