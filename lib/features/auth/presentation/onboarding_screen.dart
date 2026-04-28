import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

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
    if (username.length < 3) {
      return 'Username must be at least 3 characters';
    }
    if (username.length > 20) {
      return 'Username must be 20 characters or less';
    }
    if (!_usernameRegExp.hasMatch(username)) {
      return 'Use lowercase letters, numbers, and underscores only';
    }
    return null;
  }

  bool get _canSubmit {
    return _usernameValidationError == null &&
        _isUsernameAvailable == true &&
        !_isCheckingUsername &&
        !_isLoading;
  }

  void _onUsernameChanged() {
    _debounce?.cancel();

    setState(() {
      _isUsernameAvailable = null;
      _isCheckingUsername = false;
    });

    if (_usernameValidationError != null) {
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final username = _usernameController.text.trim();

      setState(() {
        _isCheckingUsername = true;
      });

      try {
        final exists =
            await ref.read(profileRepositoryProvider).usernameExists(username);
        if (!mounted || _usernameController.text.trim() != username) {
          return;
        }
        setState(() {
          _isUsernameAvailable = !exists;
          _isCheckingUsername = false;
        });
      } catch (_) {
        if (!mounted || _usernameController.text.trim() != username) {
          return;
        }
        setState(() {
          _isUsernameAvailable = false;
          _isCheckingUsername = false;
        });
      }
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedImage = File(picked.path);
    });
  }

  Future<void> _submit() async {
    if (!_canSubmit) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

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
        if (!mounted) {
          return;
        }
      }

      final user = PulseUser(
        id: userId,
        username: _usernameController.text.trim(),
        photoUrl: photoUrl,
        isAdmin: false,
        createdAt: DateTime.now(),
      );

      await profileRepository.createUser(user);
      if (!mounted) {
        return;
      }
      ref.invalidate(currentUserProvider);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
      setState(() {
        _isLoading = false;
      });
      return;
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
    });
  }

  Widget? _buildUsernameSuffix(
    Color colorSchemePrimary,
    Color successColor,
    Color errorColor,
  ) {
    if (_isCheckingUsername) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          height: 16,
          width: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colorSchemePrimary,
          ),
        ),
      );
    }

    if (_isUsernameAvailable == true) {
      return Icon(Icons.check_circle, color: successColor);
    }

    if (_isUsernameAvailable == false && _usernameValidationError == null) {
      return Icon(Icons.cancel, color: errorColor);
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Set up your Pulse')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: _isLoading ? null : _pickAvatar,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: colorScheme.surface,
                    backgroundImage: _selectedImage != null
                        ? FileImage(_selectedImage!)
                        : null,
                    child: _selectedImage == null
                        ? Icon(
                            Icons.person,
                            size: 50,
                            color: colorScheme.onSurface.withOpacity(0.7),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _usernameController,
                enabled: !_isLoading,
                decoration: InputDecoration(
                  labelText: 'Choose a username',
                  errorText: _usernameValidationError,
                  suffixIcon: _buildUsernameSuffix(
                    colorScheme.primary,
                    colorScheme.secondary,
                    colorScheme.error,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                child: _isLoading
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : const Text('Let\'s Go'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
