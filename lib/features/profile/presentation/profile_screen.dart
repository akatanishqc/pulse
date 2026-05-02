import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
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
    if (picked == null) return;

    setState(() => _isSaving = true);

    try {
      final repo = ref.read(profileRepositoryProvider);
      final url = await repo.uploadProfilePhoto(user.id, File(picked.path));
      if (!mounted) return;
      if (url != null) {
        await repo.updateUser(user.id, {'photo_url': url});
        if (!mounted) return;
        ref.invalidate(currentUserProvider);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _onStatusChanged(PulseUser user, String value) {
    _statusDebounce?.cancel();
    _statusDebounce = Timer(const Duration(milliseconds: 600), () async {
      try {
        await ref.read(profileRepositoryProvider).updateUser(user.id, {
          'status': value,
        });
        if (!mounted) return;
        if (!user.isGhostMode) {
          // Use the short ID (first 8 chars) for BLE advertising
          await ref.read(bleServiceProvider).startAdvertising(
                user.id.substring(0, 8),
                value,
              );
          if (!mounted) return;
        }
        ref.invalidate(currentUserProvider);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
    });
  }

  Future<void> _updateTags(PulseUser user, List<String> tags) async {
    await ref.read(profileRepositoryProvider).updateUser(user.id, {
      'tags': tags,
    });
    if (!mounted) return;
    ref.invalidate(currentUserProvider);
  }

  Future<void> _addTag(PulseUser user) async {
    final controller = TextEditingController();
    String? newTag;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Add Tag', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          content: TextField(
            controller: controller,
            maxLength: 15,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'e.g. music'),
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
                final value = controller.text
                    .trim()
                    .toLowerCase()
                    .replaceAll(' ', '');
                if (value.isNotEmpty) newTag = value;
                Navigator.of(context).pop();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (newTag == null || user.tags.contains(newTag)) return;

    final updated = [...user.tags, newTag!];
    if (updated.length > AppConstants.maxStatusTags) return;
    await _updateTags(user, updated);
  }

  Future<void> _toggleGhostMode(PulseUser user, bool value) async {
    await ref.read(profileRepositoryProvider).updateGhostMode(user.id, value);
    if (!mounted) return;
    if (value) {
      await ref.read(bleServiceProvider).stopAdvertising();
    } else {
      await ref.read(bleServiceProvider).startAdvertising(
            user.id.substring(0, 8),
            user.status,
          );
    }
    if (!mounted) return;
    ref.invalidate(currentUserProvider);
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Sign out?', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: Text(
          'You will need to sign in again to use Pulse.',
          style: GoogleFonts.inter(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (!mounted) return;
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
        error: (error, _) => Center(child: Text(error.toString())),
        data: (user) {
          if (user == null) {
            return const Center(child: Text('No profile found.'));
          }

          if (_statusSyncedUserId != user.id) {
            _statusController.text = user.status ?? '';
            _statusSyncedUserId = user.id;
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
            children: [
              // Avatar + name
              Center(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        PulseAvatar(
                          photoUrl: user.photoUrl,
                          username: user.username,
                          radius: 52,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _isSaving ? null : () => _editPhoto(user),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surface,
                                  width: 2,
                                ),
                              ),
                              child: _isSaving
                                  ? const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user.username,
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (user.isAdmin) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.amber.withOpacity(0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shield, size: 12, color: Colors.amber),
                            const SizedBox(width: 5),
                            Text(
                              'Admin',
                              style: GoogleFonts.inter(
                                color: Colors.amber,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Broadcast section
              _SectionHeader(title: 'Your Broadcast', icon: Icons.radio),
              const SizedBox(height: 14),
              TextField(
                controller: _statusController,
                maxLength: AppConstants.maxStatusLength,
                decoration: const InputDecoration(
                  labelText: "What's your vibe? (optional)",
                  hintText: 'e.g. open to chat, studying...',
                ),
                onChanged: (value) => _onStatusChanged(user, value),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in user.tags)
                    Chip(
                      label: Text(
                        '#$tag',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      deleteIcon: const Icon(Icons.close, size: 14),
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

              const SizedBox(height: 32),

              // Settings section
              _SectionHeader(title: 'Settings', icon: Icons.tune),
              const SizedBox(height: 8),

              _SettingsTile(
                title: 'Ghost Mode',
                subtitle: 'Hide yourself from nearby radars',
                icon: Icons.visibility_off_outlined,
                trailing: Switch(
                  value: user.isGhostMode,
                  onChanged: (value) => _toggleGhostMode(user, value),
                ),
              ),
              const SizedBox(height: 4),
              _SettingsTile(
                title: 'Dark Mode',
                subtitle: isDark ? 'Currently dark' : 'Currently light',
                icon: isDark ? Icons.dark_mode : Icons.light_mode,
                trailing: Switch(
                  value: isDark,
                  onChanged: (value) {
                    ref.read(themeModeProvider.notifier).setMode(
                          value ? ThemeMode.dark : ThemeMode.light,
                        );
                  },
                ),
              ),

              const SizedBox(height: 32),

              // Account section
              _SectionHeader(title: 'Account', icon: Icons.manage_accounts),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                onPressed: _signOut,
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Sign Out'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.primary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppColors.textSecondary),
        ),
        title: Text(
          title,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        trailing: trailing,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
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
        painter: _DashedBorderPainter(color: AppColors.primary, radius: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, size: 14, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(
                'Add Tag',
                style: GoogleFonts.inter(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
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
        canvas.drawPath(metric.extractPath(distance, distance + dashWidth), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
