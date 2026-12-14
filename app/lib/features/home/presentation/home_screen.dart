/// The Home screen.
///
/// Layout discipline, because this is where the owner's requirement R3 lives:
///   * the header and search bar are fixed
///   * everything below (three cards + Recent Projects) is a single scroll view
///   * the scroll view has `AlwaysScrollableScrollPhysics` so it still bounces
///     on a tall screen rather than feeling dead
///   * the content column is capped at [AppSizes.contentMaxWidth] and centred on
///     wide screens, so a tablet does not get a stretched, wrong-looking card
///
/// There is deliberately no `SingleChildScrollView` around the whole screen:
/// the nav bar must stay put, and the header scrolling away under a translucent
/// bar would be a different design.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/layout_metrics.dart';
import '../../../core/providers/app_providers.dart';
import '../../projects/application/project_actions.dart';
import '../domain/project.dart';
import '../domain/task_card_data.dart';
import 'new_project_dialog.dart';
import 'widgets/home_header.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/recent_projects_section.dart';
import 'widgets/task_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _createProject(BuildContext context, WidgetRef ref) async {
    final String? name = await showNewProjectDialog(context);
    if (name == null) return;

    // Batch 3: both create entry points go through ProjectActions, so the rule
    // for a valid name, the trimming, and the error handling are the same
    // object on Home and on the Projects dashboard. Home used to call the
    // repository directly; that was a second, silently divergent write path.
    final ProjectWriteResult result =
        await ref.read(projectActionsProvider).create(name);
    if (!context.mounted) return;

    if (result is ProjectWriteFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The project could not be saved. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    // A rejection cannot happen here: the dialog only returns a validated name.
    // If it ever did, the dialog's own field would have to show it, so the
    // correct behaviour is to do nothing rather than fail silently in a snackbar
    // that has already been dismissed.
  }

  void _openTask(BuildContext context, TaskCardData data) {
    switch (data.id) {
      case 'find-a-part':
        context.pushNamed('findPart');
      case 'fabricate':
        context.pushNamed('fabricate');
      case 'diagnose':
        context.pushNamed('diagnose');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HomeLayoutMetrics metrics = HomeLayoutMetrics.resolve(context);

    return ColoredBox(
      color: AppColors.canvas,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.contentMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    HomeHeader(
                      compact: metrics.compact,
                      onNotifications: () =>
                          context.pushNamed('notifications'),
                      onSettings: () => context.pushNamed('settings'),
                    ),
                    HomeSearchBar(
                      compact: metrics.compact,
                      onSubmitted: (String query) =>
                          _showSearchScope(context, query),
                    ),
                    _TaskCards(metrics: metrics, onOpen: _openTask),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        metrics.gutter,
                        0,
                        metrics.gutter,
                        20,
                      ),
                      child: RecentProjectsSection(
                        onCreateProject: () => _createProject(context, ref),
                        onOpenProject: (Project p) => _openProject(context, p),
                        onViewAll: () => context.pushNamed('projects'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openProject(BuildContext context, Project project) {
    // Batch 3: a project row in Recent Projects now opens the real details
    // screen. The placeholder dialog that said "arrives with the Projects
    // batch" is gone because the Projects batch arrived.
    //
    // `pushNamed` rather than `goNamed`, so Back returns to Home with its scroll
    // position intact instead of rebuilding the shell at the dashboard.
    context.pushNamed(
      'projectDetail',
      pathParameters: <String, String>{'id': project.id},
    );
  }

  void _showSearchScope(BuildContext context, String query) {
    if (query.trim().isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Search is not wired up yet'),
        content: Text(
          'You searched for “${query.trim()}”. Search needs a licensed parts '
          'catalogue and the tool index, neither of which is in this batch. '
          'Showing invented results would be worse than showing none.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _TaskCards extends StatelessWidget {
  const _TaskCards({required this.metrics, required this.onOpen});

  final HomeLayoutMetrics metrics;
  final void Function(BuildContext, TaskCardData) onOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 2dp, not 10. Combined with the section header's 6dp top padding this
      // gives the approved 8dp gap between the Diagnose card and "Recent
      // Projects"; the previous 10 + 8 = 18dp let the section float away from
      // the card block as if it were a new page. The last card's own bottom
      // spacing is untouched, and cardGap between the three cards is
      // unchanged at 10dp.
      padding: EdgeInsets.fromLTRB(metrics.gutter, 0, metrics.gutter, 2),
      child: Column(
        children: <Widget>[
          for (final TaskCardData card in TaskCardData.all)
            Padding(
              padding: EdgeInsets.only(
                bottom: card == TaskCardData.all.last
                    ? 0
                    : AppSpacing.cardGap,
              ),
              child: TaskCard(
                data: card,
                compact: metrics.compact,
                height: metrics.cardHeight,
                artworkScale: metrics.artworkScale,
                onTap: () => onOpen(context, card),
              ),
            ),
        ],
      ),
    );
  }
}
