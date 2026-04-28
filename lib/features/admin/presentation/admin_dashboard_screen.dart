import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../forums/domain/forum_model.dart';
import '../../forums/presentation/widgets/forum_card.dart';
import '../data/admin_repository.dart';

// SECURITY: This screen is router-guarded (isAdmin check).
// Supabase RLS also enforces admin-only access on verification_requests table.
// Do not rely solely on UI-level protection.

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminRepository = ref.watch(adminRepositoryProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Admin Dashboard 🛡️'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Requests'),
              Tab(text: 'All Forums'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: adminRepository.watchPendingVerificationRequests(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }

                final requests = snapshot.data ?? const [];
                if (requests.isEmpty) {
                  return const Center(child: Text('No pending requests ✅'));
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: requests.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final request = requests[index];
                    final requestId = request['id']?.toString() ?? '';
                    final forumId = request['forum_id']?.toString() ?? '';
                    final reason = request['reason']?.toString() ?? '';
                    final createdAtRaw = request['created_at'];
                    final createdAt = createdAtRaw is DateTime
                        ? createdAtRaw
                        : DateTime.tryParse(createdAtRaw?.toString() ?? '');
                    final createdAtText = createdAt == null
                        ? ''
                        : DateFormat('MMM d, y').format(createdAt);

                    final forumIdDisplay = forumId.length > 12
                        ? '${forumId.substring(0, 12)}...'
                        : forumId;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              forumIdDisplay,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              reason,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              createdAtText,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.green,
                                  ),
                                  onPressed: () async {
                                    await adminRepository.approveVerification(
                                      requestId,
                                      forumId,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Forum verified! ✓'),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Approve'),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                  onPressed: () async {
                                    await adminRepository.rejectVerification(
                                      requestId,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Request rejected.'),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Reject'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            StreamBuilder<List<ForumModel>>(
              stream: adminRepository.watchAllActiveForums(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }

                final forums = snapshot.data ?? const [];
                if (forums.isEmpty) {
                  return const Center(child: Text('No active forums.'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: forums.length,
                  itemBuilder: (context, index) {
                    final forum = forums[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Stack(
                        children: [
                          ForumCard(forum: forum),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton(
                              color: Colors.red,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Remove forum?'),
                                    content: const Text(
                                      'This will close the forum and delete its images.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(true),
                                        child: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                );

                                if (confirmed != true) {
                                  return;
                                }

                                await adminRepository.deleteForumAsAdmin(
                                  forum.id,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Forum removed.'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
