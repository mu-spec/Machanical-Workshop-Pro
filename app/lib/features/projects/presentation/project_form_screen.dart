/// Create and rename, in one form.
///
/// The reference separates these into two screens with the same field. Rather
/// than duplicate the field, its validation, its error state and its save logic,
/// this one widget serves both routes: [existing] is null for create and the
/// current project for rename. The two screens honestly differ in title, hint,
/// button label and what happens on success - everything else is shared by
/// construction, so the two entry points cannot drift apart.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart' show ProjectFilter;
import '../../home/domain/project.dart';
import '../application/project_actions.dart';
import '../domain/project_name.dart';
import 'widgets/projects_scaffold.dart';

class ProjectFormScreen extends ConsumerWidget {
  const ProjectFormScreen({this.existingId, super.key});

  /// Null when creating; the project id when renaming.
  ///
  /// An id rather than a [Project] because the edit route is addressable by URL:
  /// a link to `/:id/edit` must load the row itself. Passing a hydrated object
  /// made that impossible, which is why this screen resolves the project from
  /// the database before showing the form.
  final String? existingId;

  bool get _isEdit => existingId != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_isEdit) return const _ProjectForm();

    final AsyncValue<Project?> async =
        ref.watch(projectByIdProvider(existingId!));
    return async.when(
      loading: () => ProjectsScaffold(
        title: 'Rename project',
        onBack: () => Navigator.of(context).maybePop(),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.blue600,
              semanticsLabel: 'Loading project',
            ),
          ),
        ),
      ),
      error: (Object error, StackTrace stack) => ProjectsScaffold(
        title: 'Rename project',
        onBack: () => Navigator.of(context).maybePop(),
        child: _FormUnavailable(
          body: 'The local database did not respond. Nothing has been changed.',
          onRetry: () => ref.invalidate(projectByIdProvider(existingId!)),
        ),
      ),
      data: (Project? project) {
        if (project == null) {
          // The project was deleted while this screen was in the stack. Saying
          // so is the only honest option; renaming a row that no longer exists
          // would silently create a duplicate.
          return ProjectsScaffold(
            title: 'Rename project',
            onBack: () => Navigator.of(context).maybePop(),
            child: const _FormUnavailable(
              body: 'This project no longer exists, so there is nothing to '
                  'rename.',
            ),
          );
        }
        return _ProjectForm(existing: project);
      },
    );
  }
}

class _ProjectForm extends ConsumerStatefulWidget {
  const _ProjectForm({this.existing});

  final Project? existing;

  @override
  ConsumerState<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends ConsumerState<_ProjectForm> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.existing?.name ?? '');
  late final FocusNode _focusNode = FocusNode();

  ProjectNameValidation _validation =
      const ProjectNameValidation.invalid(ProjectNameIssue.empty);

  /// Errors are not shown before the user has had a chance to type, and not
  /// while a save is in flight.
  bool _touched = false;
  bool _saving = false;
  String? _failure;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    // An existing name is by definition valid, so the button starts enabled.
    _validation = ProjectName.validate(_controller.text);
    _controller.addListener(() {
      final ProjectNameValidation next = ProjectName.validate(_controller.text);
      if (next.isValid != _validation.isValid ||
          next.issue != _validation.issue) {
        setState(() => _validation = next);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    // Tapping Save with an empty field is a real attempt, so show why it failed
    // rather than leaving a dead button with no explanation.
    setState(() {
      _touched = true;
      _failure = null;
    });
    if (!_validation.isValid) return;

    setState(() => _saving = true);
    final ProjectActions actions = ref.read(projectActionsProvider);
    final ProjectWriteResult result = _isEdit
        ? await actions.rename(widget.existing!, _controller.text)
        : await actions.create(_controller.text);

    if (!mounted) return;

    switch (result) {
      case ProjectSaved():
        if (_isEdit) {
          // Back to the details screen the rename came from, which re-reads the
          // row from the database and shows the new name.
          Navigator.of(context).pop(true);
        } else {
          // Clear any search or date band that would hide the project we just
          // created. Landing on a dashboard where the new row is invisible
          // looks like the save failed.
          ref.read(projectSearchProvider.notifier).state = '';
          ref.read(projectFilterProvider.notifier).state = ProjectFilter.all;
          // Then back to the dashboard. It is the destination the create route
          // was pushed from, so Back from there still leaves the app rather
          // than re-entering a filled-in form.
          Navigator.of(context).pop();
        }
      case ProjectRejected(:final ProjectNameValidation validation):
        setState(() {
          _saving = false;
          _validation = validation;
          _touched = true;
        });
      case ProjectConflict(:final String message):
        setState(() {
          _saving = false;
          _failure = message;
        });
      case ProjectWriteFailed():
        setState(() {
          _saving = false;
          _failure = 'The project could not be saved. Please try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showError = _touched && !_validation.isValid;

    return ProjectsScaffold(
      title: _isEdit ? 'Rename project' : 'New project',
      subtitle: _isEdit
          ? 'Change the name of this project'
          : 'Give it a name you will recognise later',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.smm,
          AppSpacing.gutter,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Project name', style: AppTypography.fieldLabel),
                const SizedBox(height: AppSpacing.smm),
                TextField(
                  key: const ValueKey<String>('project-name-field'),
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: !_isEdit,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  maxLength: ProjectName.maxLength,
                  style: AppTypography.fieldValue,
                  onChanged: (_) {
                    if (!_touched) setState(() => _touched = true);
                  },
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'e.g. Reducer R-204',
                    hintStyle: AppTypography.searchHint,
                    filled: true,
                    fillColor: AppColors.surface100,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: _border(AppColors.border, 1),
                    enabledBorder: _border(
                      showError ? AppColors.danger : AppColors.border,
                      showError ? 1.4 : 1,
                    ),
                    focusedBorder: _border(AppColors.blue600, 1.6),
                  ),
                ),
                if (showError) ...<Widget>[
                  const SizedBox(height: AppSpacing.smm),
                  // Icon plus text plus a live region: colour alone is not the
                  // signal, and a screen reader announces the change because
                  // this sits in a Semantics liveRegion.
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _validation.message,
                            style: AppTypography.fieldError,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_failure != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(AppRadius.action),
                      border: Border.all(color: AppColors.dangerLine),
                    ),
                    child: Text(
                      _failure!,
                      style: AppTypography.fieldError,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            key: const ValueKey<String>('project-form-submit'),
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue600,
              minimumSize: const Size.fromHeight(AppSizes.actionHeight),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.action),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.white,
                      semanticsLabel: 'Saving',
                    ),
                  )
                : Text(
                    _isEdit ? 'Save changes' : 'Create project',
                    style: AppTypography.actionLabel,
                  ),
          ),
        ],
      ),
    );
  }

  static OutlineInputBorder _border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.search),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

/// Shown when the project being renamed cannot be loaded. Says why, and offers
/// the only two real ways forward.
class _FormUnavailable extends StatelessWidget {
  const _FormUnavailable({required this.body, this.onRetry});

  final String body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.error_outline_rounded,
              size: 30,
              color: AppColors.ink500,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              body,
              style: AppTypography.emptyBody,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.smm),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Try again'))
            else
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Go back'),
              ),
          ],
        ),
      ),
    );
  }
}
