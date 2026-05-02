import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_theme.dart';
import '../data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/user_model.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static final _usernameRegExp = RegExp(r'^[a-z0-9_]+$');

  final TextEditingController _usernameController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  Timer? _debounce;
  File? _selectedImage;
  bool _isLoading = false;
  bool _isCheckingUsername = false;
  bool? _isUsernameAvailable;

  @override
  void initState() {
    super.initState();
    _usernameController.addListener(_onUsernameChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _usernameController
      ..removeListener(_onUsernameChanged)
      ..dispose();
    super.dispose();
  }

  String? get _usernameValidationError {
    final username = _usernameController.text.trim();
    if (username.length < 3) return 'At least 3 characters';
    if (username.length > 20) return '20 characters or less';
    if (!_usernameRegExp.hasMatch(username)) {
      return 'Lowercase letters, numbers, underscores only';
    }
    return null;
  }

  bool get _canSubmit =>
      _usernameValidationError == null &&
      _isUsernameAvailable == true &&
      !_isCheckingUsername &&
      !_isLoading;

  void _onUsernameChanged() {
    _debounce?.cancel();
    setState(() {
      _isUsernameAvailable = null;
      _isCheckingUsername = false;
    });

    if (_usernameValidationError != null) return;

    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final username = _usernameController.text.trim();
      setState(() => _isCheckingUsername = true);

      try {
        final exists =
            await ref.read(profileRepositoryProvider).usernameExists(username);
        if (!mounted || _usernameController.text.trim() != username) return;
        setState(() {
          _isUsernameAvailable = !exists;
          _isCheckingUsername = false;
        });
      } catch (_) {
        if (!mounted || _usernameController.text.trim() != username) return;
        setState(() {
          _isUsernameAvailable = false;
          _isCheckingUsername = false;
        });
      }
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() => _selectedImage = File(picked.path));
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _isLoading = true);

    try {
      final authRepository = ref.read(authRepositoryProvider);
      final profileRepository = ref.read(profileRepositoryProvider);
      final userId = authRepository.currentUserId;
      if (userId == null) {
        throw Exception('No authenticated user found. Please sign in again.');
      }

      String? photoUrl;
      if (_selectedImage != null) {
        photoUrl = await profileRepository.uploadProfilePhoto(
          userId,
          _selectedImage!,
        );
        if (!mounted) return;
      }

      final user = PulseUser(
        id: userId,
        username: _usernameController.text.trim(),
        photoUrl: photoUrl,
        isAdmin: false,
        createdAt: DateTime.now(),
      );

      await profileRepository.createUser(user);
      if (!mounted) return;
      ref.invalidate(currentUserProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
      setState(() => _isLoading = false);
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Text(
                'Set up your Pulse',
                style: GoogleFonts.inter(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This is how others will see you on the radar.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 36),

              // Avatar picker
              Center(
                child: GestureDetector(
                  onTap: _isLoading ? null : _pickAvatar,
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary.withOpacity(0.4),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.2),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 56,
                          backgroundColor: AppColors.surfaceCard,
                          backgroundImage: _selectedImage != null
                              ? FileImage(_selectedImage!)
                              : null,
                          child: _selectedImage == null
                              ? Icon(
                                  Icons.person,
                                  size: 52,
                                  color: AppColors.textMuted,
                                )
                              : null,
                        ),
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Tap to add a photo (optional)',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Username field
              TextField(
                controller: _usernameController,
                enabled: !_isLoading,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Username',
                  hintText: 'e.g. alex_explores',
                  helperText: 'lowercase · letters · numbers · underscores',
                  errorText: _usernameController.text.isNotEmpty
                      ? _usernameValidationError
                      : null,
                  suffixIcon: _buildUsernameSuffix(),
                ),
              ),

              const SizedBox(height: 32),

              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        "Let's Go",
                        style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildUsernameSuffix() {
    if (_isCheckingUsername) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          height: 16,
          width: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
      );
    }

    if (_isUsernameAvailable == true) {
      return const Icon(Icons.check_circle_rounded, color: AppColors.success);
    }

    if (_isUsernameAvailable == false && _usernameValidationError == null) {
      return const Icon(Icons.cancel_rounded, color: AppColors.error);
    }

    return null;
  }
}
