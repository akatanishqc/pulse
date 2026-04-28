import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/pulse_avatar.dart';
import '../../auth/data/auth_repository.dart';
import '../../radar/data/ble_service.dart';
import '../data/profile_repository.dart';
import '../domain/user_model.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final TextEditingController _statusController = TextEditingController();
  Timer? _statusDebounce;
  bool _isSaving = false;
  String? _statusSyncedUserId;

  @override
  void dispose() {
    _statusDebounce?.cancel();
    _statusController.dispose();
    super.dispose();
  }

  Future<void> _editPhoto(PulseUser user) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final repo = ref.read(profileRepositoryProvider);
      final url = await repo.uploadProfilePhoto(user.id, File(picked.path));
      if (!mounted) {
        return;
      }
      if (url != null) {
        await repo.updateUser(user.id, {'photo_url': url});
        if (!mounted) {
          return;
        }
        ref.invalidate(currentUserProvider);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _onStatusChanged(PulseUser user, String value) {
    _statusDebounce?.cancel();
    _statusDebounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        await ref.read(profileRepositoryProvider).updateUser(user.id, {
          'status': value,
        });
        if (!mounted) {
          return;
        }
        if (!user.isGhostMode) {
          await ref.read(bleServiceProvider).startAdvertising(user.id, value);
          if (!mounted) {
            return;
          }
        }
        ref.invalidate(currentUserProvider);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
    });
  }

  Future<void> _updateTags(PulseUser user, List<String> tags) async {
    await ref.read(profileRepositoryProvider).updateUser(user.id, {
      'tags': tags,
    });
    if (!mounted) {
      return;
    }
    ref.invalidate(currentUserProvider);
  }

  Future<void> _addTag(PulseUser user) async {
    final controller = TextEditingController();
    String? newTag;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Tag'),
          content: TextField(
            controller: controller,
            maxLength: 15,
            decoration: const InputDecoration(hintText: 'music'),
            onChanged: (value) {
              final normalized = value.toLowerCase().replaceAll(' ', '');
              if (normalized != value) {
                controller.value = TextEditingValue(
                  text: normalized,
                  selection: TextSelection.collapsed(offset: normalized.length),
                );
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim().toLowerCase().replaceAll(
                      ' ',
                      '',
                    );
                if (value.isNotEmpty) {
                  newTag = value;
                }
                Navigator.of(context).pop();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (newTag == null) {
      return;
    }

    if (user.tags.contains(newTag)) {
      return;
    }

    final updated = [...user.tags, newTag!];
    if (updated.length > AppConstants.maxStatusTags) {
      return;
    }
    await _updateTags(user, updated);
  }

  Future<void> _toggleGhostMode(PulseUser user, bool value) async {
    await ref.read(profileRepositoryProvider).updateGhostMode(user.id, value);
    if (!mounted) {
      return;
    }
    if (value) {
      await ref.read(bleServiceProvider).stopAdvertising();
    } else {
      await ref.read(bleServiceProvider).startAdvertising(user.id, user.status);
    }
    if (!mounted) {
      return;
    }
    ref.invalidate(currentUserProvider);
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to use Pulse.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (!mounted) {
      return;
    }

    if (confirmed == true) {
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text(error.toString())),
        data: (user) {
          if (user == null) {
            return const Center(child: Text('No profile found.'));
          }

          if (_statusSyncedUserId != user.id) {
            _statusController.text = user.status ?? '';
            _statusSyncedUserId = user.id;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Column(
                children: [
                  PulseAvatar(
                    photoUrl: user.photoUrl,
                    username: user.username,
                    radius: 50,
                  ),
                  TextButton(
                    onPressed: _isSaving ? null : () => _editPhoto(user),
                    child: _isSaving
                        ? const SizedBox(
                            height: 14,
                            width: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Edit Photo'),
                  ),
                  Text(
                    user.username,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _SectionHeader(title: 'Your Broadcast 📡'),
              TextField(
                controller: _statusController,
                maxLength: AppConstants.maxStatusLength,
                decoration: const InputDecoration(
                  labelText: 'What\'s your vibe? (optional)',
                ),
                onChanged: (value) => _onStatusChanged(user, value),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in user.tags)
                    Chip(
                      label: Text('#$tag'),
                      deleteIcon: const Icon(Icons.close),
                      onDeleted: () async {
                        final updated =
                            user.tags.where((t) => t != tag).toList();
                        await _updateTags(user, updated);
                      },
                    ),
                  if (user.tags.length < AppConstants.maxStatusTags)
                    _DashedAddTagChip(onTap: () => _addTag(user)),
                ],
              ),
              const SizedBox(height: 26),
              const _SectionHeader(title: 'Settings'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ghost Mode'),
                subtitle: const Text('Hide from nearby radars'),
                trailing: Switch(
                  value: user.isGhostMode,
                  onChanged: (value) => _toggleGhostMode(user, value),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Mode'),
                trailing: Switch(
                  value: isDark,
                  onChanged: (value) {
                    ref.read(themeModeProvider.notifier).setMode(
                          value ? ThemeMode.dark : ThemeMode.light,
                        );
                  },
                ),
              ),
              const SizedBox(height: 26),
              const _SectionHeader(title: 'Account'),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                ),
                onPressed: _signOut,
                child: const Text('Sign Out'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Divider(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
        ),
      ],
    );
  }
}

class _DashedAddTagChip extends StatelessWidget {
  const _DashedAddTagChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: Theme.of(context).colorScheme.secondary,
          radius: 20,
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text('Add Tag'),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    const dashWidth = 5.0;
    const dashSpace = 3.0;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics();

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;

    for (final metric in metrics) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
