import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/routes/app_routes.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color: Theme.of(context).colorScheme.onSurface,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppStrings.profileTitle,
          style: AppTextStyles.poppinsHeading3.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.edit, color: Theme.of(context).primaryColor),
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.editProfile);
            },
            tooltip: 'Editar perfil',
          ),
        ],
      ),
      body: Consumer<AuthViewModel>(
        builder: (context, authViewModel, child) {
          final user = authViewModel.currentUser;

          if (user == null) {
            return Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).primaryColor,
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 20),

                // Foto de perfil con S3
                _buildS3ProfilePhoto(user.profilePhoto)
                    .animate()
                    .fadeIn(duration: 600.ms)
                    .scale(begin: const Offset(0.8, 0.8)),

                const SizedBox(height: 40),

                // Campo de nombre (no editable)
                _buildReadOnlyField(
                      label: AppStrings.profileName,
                      value: user.fullName,
                    )
                    .animate(delay: 200.ms)
                    .fadeIn(duration: 500.ms)
                    .slideX(begin: 0.3),

                const SizedBox(height: 16),

                // Campo de email (no editable)
                _buildReadOnlyField(
                      label: AppStrings.profileEmail,
                      value: user.email ?? '',
                    )
                    .animate(delay: 300.ms)
                    .fadeIn(duration: 500.ms)
                    .slideX(begin: 0.3),

                const SizedBox(height: 16),

                // Campo de teléfono (no editable)
                _buildPhoneField(user.phone)
                    .animate(delay: 400.ms)
                    .fadeIn(duration: 500.ms)
                    .slideX(begin: 0.3),

                const SizedBox(height: 40),

                // Botón de guardar (solo para la foto)
                _buildSaveButton()
                    .animate(delay: 500.ms)
                    .fadeIn(duration: 500.ms)
                    .slideY(begin: 0.3),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildS3ProfilePhoto(String? photoUrl) {
    return Column(
      children: [
        SimpleImageUploadWidget(
          currentImageUrl: photoUrl,
          imageType: 'profile',
          onImageUploaded: (imageUrl) async {
            print('✅ [PROFILE] Foto de perfil actualizada: $imageUrl');

            // Actualizar el usuario en el AuthViewModel
            final authViewModel = context.read<AuthViewModel>();
            await authViewModel.updateUserProfilePhoto(imageUrl);

            if (mounted) {
              NotificationService.showSuccess(
                'Foto de perfil actualizada correctamente',
              );
            }
          },
          onError: (error) {
            print('❌ [PROFILE] Error en foto de perfil: $error');
            if (mounted) {
              NotificationService.showError(
                'Error al actualizar la foto: $error',
              );
            }
          },
          size: 120,
          isCircular: true,
          placeholder: 'Toca para cambiar foto',
        ),
        const SizedBox(height: 12),
        Text(
          AppStrings.profileUpdatePhoto,
          style: AppTextStyles.interBodySmall.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.interBodySmall.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            value.isEmpty ? 'No especificado' : value,
            style: AppTextStyles.interInput.copyWith(
              color:
                  value.isEmpty
                      ? Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.5)
                      : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhoneField(String phone) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.profilePhone,
          style: AppTextStyles.interBodySmall.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(Icons.phone, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 12),
              Text(
                phone,
                style: AppTextStyles.interInput.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _saveChanges,
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: Text(
          AppStrings.profileSave,
          style: AppTextStyles.poppinsButton.copyWith(color: Colors.white),
        ),
      ),
    );
  }

  void _saveChanges() {
    NotificationService.showSuccess('Cambios guardados correctamente');
  }
}
