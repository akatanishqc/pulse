import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../auth/data/auth_repository.dart';
import '../../radar/presentation/radar_screen.dart';
import '../data/forum_repository.dart';
import '../domain/forum_model.dart';
import 'widgets/forum_card.dart';

final forumsListProvider = StreamProvider<List<ForumModel>>((ref) {
  // Wire to actual BLE radar state
  final radarAsync = ref.watch(radarNotifierProvider);
  final nearbyUsers = radarAsync.value ?? const [];

  final hostUids = nearbyUsers
      .map((u) => u.pulseUser?.id)
      .whereType<String>()
      .toSet()
      .toList();

  final currentUserId = ref.watch(authRepositoryProvider).currentUserId;
  if (currentUserId != null && !hostUids.contains(currentUserId)) {
    hostUids.add(currentUserId);
  }

  final forumRepository = ref.watch(forumRepositoryProvider);
  return forumRepository
      .watchNearbyForums(hostUids)
      .map(
        (forums) =>
            forums.where((f) => f.computedStatus != 'closed').toList(),
      );
});

class ForumsListScreen extends ConsumerWidget {
  const ForumsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forumsAsync = ref.watch(forumsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Local Forums'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              onPressed: () => _showCreateForumSheet(context, ref),
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.3),
                  ),
                ),
                child: const Icon(Icons.add, size: 18, color: AppColors.primary),
              ),
            ),
          ),
        ],
      ),
      body: forumsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40, color: AppColors.error),
                const SizedBox(height: 12),
                Text(error.toString(), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        data: (forums) {
          if (forums.isEmpty) {
            return _EmptyForumsState(
              onCreateTap: () => _showCreateForumSheet(context, ref),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            itemCount: forums.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => ForumCard(forum: forums[index]),
          );
        },
      ),
    );
  }

  Future<void> _showCreateForumSheet(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        var isLoading = false;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final canCreate =
                controller.text.trim().isNotEmpty && !isLoading;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: AppColors.borderSubtle,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Create a Forum',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Visible to people with BLE nearby.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    maxLength: AppConstants.maxForumNameLength,
                    autofocus: true,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Forum name',
                      hintText: 'e.g. Coffee chat, Study group...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: canCreate
                        ? () async {
                            final currentUserId = ref
                                .read(authRepositoryProvider)
                                .currentUserId;
                            if (currentUserId == null) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('Please sign in again.'),
                                ),
                              );
                              return;
                            }

                            setModalState(() => isLoading = true);

                            try {
                              final newForumId = await ref
                                  .read(forumRepositoryProvider)
                                  .createForum(
                                    currentUserId,
                                    controller.text.trim(),
                                  );

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                                context.go('/forums/$newForumId');
                              }
                            } catch (error) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(error.toString())),
                                );
                              }
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => isLoading = false);
                              }
                            }
                          }
                        : null,
                    child: isLoading
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Create Forum'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    controller.dispose();
  }
}

class _EmptyForumsState extends StatelessWidget {
  const _EmptyForumsState({required this.onCreateTap});

  final VoidCallback onCreateTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary.withOpacity(0.2)),
              ),
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 36,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No forums nearby',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start a local forum and invite nearby people to join.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onCreateTap,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create Forum'),
            ),
          ],
        ),
      ),
    );
  }
}
