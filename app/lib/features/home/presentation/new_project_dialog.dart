/// "Create your first project" / "New project" dialog.
///
/// Deliberately minimal: a name is the only required field, because a project's
/// parts, cut plans and quotes come from later batches. Asking for anything else
/// now would be collecting data the app cannot use.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../projects/domain/project_name.dart';

/// Shows the dialog and resolves to the entered name, or null if cancelled.
Future<String?> showNewProjectDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext context) => const _NewProjectDialog(),
  );
}

class _NewProjectDialog extends StatefulWidget {
  const _NewProjectDialog();

  @override
  State<_NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<_NewProjectDialog> {
  final TextEditingController _controller = TextEditingController();

  /// The live validation result. Same rule set as the Projects dashboard's
  /// full-screen create route, because both read [ProjectName]; the two entry
  /// points must not disagree about what a valid name is.
  ProjectNameValidation _validation =
      const ProjectNameValidation.invalid(ProjectNameIssue.empty);

  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final ProjectNameValidation next =
          ProjectName.validate(_controller.text);
      if (next.isValid != _validation.isValid ||
          next.message != _validation.message) {
        setState(() => _validation = next);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text('New project', style: AppTypography.stubTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Give it a name you will recognise later.',
            style: AppTypography.stubBody,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            maxLength: 120,
            onChanged: (_) {
              if (!_touched) setState(() => _touched = true);
            },
            onSubmitted: (_) {
              if (_validation.isValid) {
                Navigator.of(context).pop(_validation.value);
              }
            },
            decoration: InputDecoration(
              labelText: 'Project name',
              counterText: '',
              filled: true,
              fillColor: AppColors.surface100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.search),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.search),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.search),
                borderSide: const BorderSide(color: AppColors.blue600, width: 1.6),
              ),
            ),
          ),
          // Shown only after the field has been touched, so the dialog does not
          // open already shouting at the user.
          if (_touched && !_validation.isValid) ...<Widget>[
            const SizedBox(height: 8),
            Text(_validation.message, style: AppTypography.fieldError),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
            foregroundColor: AppColors.ink600,
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _validation.isValid
              ? () => Navigator.of(context).pop(_validation.value)
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue600,
            minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.action),
            ),
          ),
          child: const Text('Create'),
        ),
      ],
    );
  }
}
