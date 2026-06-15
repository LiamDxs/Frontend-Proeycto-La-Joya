import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';
import 'package:provider/provider.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  late TextEditingController _nombreController;
  late TextEditingController _telefonoController;
  File? _localImage;
  String? _uploadedImageUrl;

  @override
  void initState() {
    super.initState();
    final driver = context.read<DriverAuthViewModel>().currentDriver;
    _nombreController = TextEditingController(
      text: driver?.nombreCompleto ?? '',
    );
    _telefonoController = TextEditingController(text: driver?.telefono ?? '');
    _uploadedImageUrl = driver?.fotoPerfil;
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _telefonoController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        _localImage = File(picked.path);
      });
      // Subir la imagen al backend y obtener la URL
      final viewModel = context.read<DriverAuthViewModel>();
      final url = await viewModel.uploadFile(picked.path, 'perfil');
      if (url != null) {
        setState(() {
          _uploadedImageUrl = url;
        });
      } else if (viewModel.error != null) {
        NotificationService.showError(viewModel.error!);
      }
    }
  }

  Future<void> _updateProfile(BuildContext context) async {
    final viewModel = context.read<DriverAuthViewModel>();
    final success = await viewModel.updateProfile(
      nombreCompleto: _nombreController.text,
      telefono: _telefonoController.text,
      fotoPerfil: _uploadedImageUrl,
    );
    if (success) {
      NotificationService.showSuccess('Perfil actualizado exitosamente');
      setState(() {});
    } else if (viewModel.error != null) {
      NotificationService.showError(viewModel.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DriverAuthViewModel>();
    final driver = viewModel.currentDriver;

    if (!viewModel.isAuthenticated) {
      // Redirige automáticamente si no está autenticado
      Future.microtask(() {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/driver-login',
          (_) => false,
        );
      });
      return const SizedBox.shrink();
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Mi Perfil',
          style: AppTextStyles.poppinsHeading3.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
      body:
          driver == null
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Theme.of(context).primaryColor,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Cargando perfil...',
                      style: AppTextStyles.interBodySmall.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              )
              : SingleChildScrollView(
                child: Column(
                  children: [
                    // Header con imagen de perfil
                    Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(24),
                              bottomRight: Radius.circular(24),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Theme.of(
                                  context,
                                ).colorScheme.shadow.withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 32,
                              horizontal: 24,
                            ),
                            child: Column(
                              children: [
                                // Avatar con indicador de cámara
                                Stack(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Theme.of(
                                            context,
                                          ).primaryColor.withValues(alpha: 0.2),
                                          width: 4,
                                        ),
                                      ),
                                      child: CircleAvatar(
                                        radius: 60,
                                        backgroundColor:
                                            Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
                                        backgroundImage:
                                            _localImage != null
                                                ? FileImage(_localImage!)
                                                : (_uploadedImageUrl != null &&
                                                        _uploadedImageUrl!
                                                            .isNotEmpty
                                                    ? NetworkImage(
                                                      _uploadedImageUrl!,
                                                    )
                                                    : null),
                                        child:
                                            (_localImage == null &&
                                                    (_uploadedImageUrl ==
                                                            null ||
                                                        _uploadedImageUrl!
                                                            .isEmpty))
                                                ? Icon(
                                                  Icons.person,
                                                  size: 50,
                                                  color:
                                                      Theme.of(
                                                        context,
                                                      ).colorScheme.onSurface,
                                                )
                                                : null,
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: GestureDetector(
                                        onTap: _pickImage,
                                        child: Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color:
                                                Theme.of(context).primaryColor,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 3,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Theme.of(context)
                                                    .primaryColor
                                                    .withValues(alpha: 0.3),
                                                blurRadius: 8,
                                                offset: Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            Icons.camera_alt,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 16),
                                Text(
                                  driver.nombreCompleto ?? 'Conductor',
                                  style: AppTextStyles.poppinsHeading2.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Conductor verificado',
                                  style: AppTextStyles.interBodySmall.copyWith(
                                    color: Colors.green,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 600.ms)
                        .slideY(begin: -0.3, end: 0),

                    // Formulario de edición
                    Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Información Personal',
                                style: AppTextStyles.poppinsHeading3.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              SizedBox(height: 24),

                              // Campo de nombre
                              _buildInputField(
                                controller: _nombreController,
                                label: 'Nombre Completo',
                                icon: Icons.person_outline,
                                keyboardType: TextInputType.name,
                              ),

                              SizedBox(height: 20),

                              // Campo de teléfono
                              _buildInputField(
                                controller: _telefonoController,
                                label: 'Número de Teléfono',
                                icon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                              ),

                              SizedBox(height: 40),

                              // Botón de actualizar
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed:
                                      viewModel.isLoading
                                          ? null
                                          : () => _updateProfile(context),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        Theme.of(context).primaryColor,
                                    disabledBackgroundColor: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 0,
                                    shadowColor: Theme.of(
                                      context,
                                    ).primaryColor.withValues(alpha: 0.3),
                                  ),
                                  child:
                                      viewModel.isLoading
                                          ? SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                          : Text(
                                            'Actualizar Perfil',
                                            style: AppTextStyles.poppinsButton
                                                .copyWith(color: Colors.white),
                                          ),
                                ),
                              ),

                              SizedBox(height: 24),

                              // Información adicional
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                        .withValues(alpha: 0.2),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      size: 20,
                                    ),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Mantén tu información actualizada para brindar el mejor servicio a los pasajeros.',
                                        style: AppTextStyles.interBodySmall
                                            .copyWith(
                                              color:
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 800.ms, delay: 300.ms)
                        .slideX(begin: 0.3, end: 0),
                  ],
                ),
              ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.interBodySmall.copyWith(
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Theme.of(
                  context,
                ).colorScheme.shadow.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            style: AppTextStyles.interInput.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(
                icon,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 20,
              ),
              hintText: 'Ingresa tu $label',
              hintStyle: AppTextStyles.interInputHint.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
