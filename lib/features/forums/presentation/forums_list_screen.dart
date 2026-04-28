import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/data/auth_repository.dart';
import '../../radar/domain/nearby_user.dart';
import '../data/forum_repository.dart';
import '../domain/forum_model.dart';
import 'widgets/forum_card.dart';

// Placeholder source for nearby users until radar state wiring is connected.
final radarNotifierProvider = Provider<List<NearbyUser>>((ref) => const []);

final forumsListProvider = StreamProvider<List<ForumModel>>((ref) {
  final nearbyUsers = ref.watch(radarNotifierProvider);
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
            forums.where((forum) => forum.computedStatus != 'closed').toList(),
      );
});

class ForumsListScreen extends ConsumerWidget {
  const ForumsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forumsAsync = ref.watch(forumsListProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Local Forums'),
        actions: [
          IconButton(
            onPressed: () => _showCreateForumSheet(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: forumsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text(error.toString())),
        data: (forums) {
          if (forums.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 44,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    const SizedBox(height: 12),
                    const Text('No local forums nearby.'),
                    const SizedBox(height: 6),
                    Text(
                      'Start one below 👇',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => _showCreateForumSheet(context, ref),
                      child: const Text('Create Forum'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: forums.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => ForumCard(forum: forums[index]),
          );
        },
      ),
    );
  }

  Future<void> _showCreateForumSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        var isLoading = false;

        return StatefulBuilder(
          builder: (context, setModalState) {
            final canCreate =
                controller.text.trim().isNotEmpty && isLoading == false;

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Create Forum',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    maxLength: AppConstants.maxForumNameLength,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(labelText: 'Forum name'),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: canCreate
                        ? () async {
                            final currentUserId = ref
                                .read(authRepositoryProvider)
                                .currentUserId;
                            if (currentUserId == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please sign in again.'),
                                ),
                              );
                              return;
                            }

                            setModalState(() {
                              isLoading = true;
                            });

                            try {
                              final newForumId = await ref
                                  .read(forumRepositoryProvider)
                                  .createForum(
                                    currentUserId,
                                    controller.text.trim(),
                                  );

                              if (context.mounted) {
                                Navigator.of(context).pop();
                                context.go('/forums/$newForumId');
                              }
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(error.toString())),
                                );
                              }
                            } finally {
                              if (context.mounted) {
                                setModalState(() {
                                  isLoading = false;
                                });
                              }
                            }
                          }
                        : null,
                    child: isLoading
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create'),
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
