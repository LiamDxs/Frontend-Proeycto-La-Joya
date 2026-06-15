import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/domain/entities/driver_entity.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

class DriverVehicleScreen extends StatefulWidget {
  const DriverVehicleScreen({Key? key}) : super(key: key);

  @override
  State<DriverVehicleScreen> createState() => _DriverVehicleScreenState();
}

class _DriverVehicleScreenState extends State<DriverVehicleScreen> {
  VehiculoEntity? _vehicle;
  bool _isEditing = false;
  final TextEditingController _plateController = TextEditingController();
  File? _localImage;
  String? _uploadedUrl;
  bool _isPickingImage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadVehicle());
  }

  Future<void> _loadVehicle() async {
    final viewModel = context.read<DriverAuthViewModel>();

    final cachedVehicles = viewModel.currentDriver?.vehiculos;
    if (cachedVehicles != null && cachedVehicles.isNotEmpty) {
      setState(() {
        _vehicle = cachedVehicles.first;
        _plateController.text = _vehicle!.placa;
        _uploadedUrl = _vehicle!.fotoLateral;
      });
      return;
    }

    // Caso contrario, obtenerlos del backend
    final vehicles = await viewModel.fetchVehicles();
    if (vehicles.isNotEmpty) {
      setState(() {
        _vehicle = vehicles.first;
        _plateController.text = _vehicle!.placa;
        _uploadedUrl = _vehicle!.fotoLateral;
      });
    }
  }

  Future<void> _pickImage() async {
    if (_isPickingImage) return;
    _isPickingImage = true;
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        setState(() {
          _localImage = File(picked.path);
        });
        final url = await context.read<DriverAuthViewModel>().uploadFile(
          picked.path,
          'lateral',
        );
        if (url != null) {
          setState(() {
            _uploadedUrl = url;
          });
        }
      }
    } finally {
      _isPickingImage = false;
    }
  }

  Future<void> _save() async {
    if (_vehicle == null) return;
    final plate = _plateController.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}-[0-9]{3}$').hasMatch(plate)) {
      NotificationService.showWarning('Formato de placa inválido');
      return;
    }
    final viewModel = context.read<DriverAuthViewModel>();
    final success = await viewModel.updateVehicle(
      _vehicle!.id,
      placa: plate,
      fotoLateral: _uploadedUrl,
    );
    if (success) {
      NotificationService.showSuccess('Vehículo actualizado');
      setState(() {
        _isEditing = false;
      });
      await _loadVehicle();
    } else if (viewModel.error != null) {
      NotificationService.showError(viewModel.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DriverAuthViewModel>();
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Mi Vehículo',
          style: AppTextStyles.poppinsHeading3.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
      body:
          viewModel.isLoading && _vehicle == null
              ? const Center(child: CircularProgressIndicator())
              : _vehicle == null
              ? Center(
                child: Text(
                  'No tienes un vehículo registrado',
                  style: AppTextStyles.interBody.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              )
              : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                          'Placa',
                          style: AppTextStyles.interBodySmall.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 600.ms)
                        .slideX(begin: -0.3, end: 0),
                    const SizedBox(height: 8),
                    _isEditing
                        ? _buildInputField()
                        : Text(
                              _vehicle!.placa,
                              style: AppTextStyles.poppinsHeading3.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            )
                            .animate()
                            .fadeIn(duration: 800.ms, delay: 200.ms)
                            .slideX(begin: 0.3, end: 0),
                    const SizedBox(height: 24),
                    Text(
                          'Foto lateral',
                          style: AppTextStyles.interBodySmall.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 600.ms, delay: 400.ms)
                        .slideX(begin: -0.3, end: 0),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _isEditing ? _pickImage : null,
                      child: Container(
                            width: double.infinity,
                            height: 180,
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outline.withValues(alpha: 0.3),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.shadow.withValues(alpha: 0.1),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child:
                                _localImage != null
                                    ? Image.file(
                                      _localImage!,
                                      fit: BoxFit.cover,
                                    )
                                    : (_uploadedUrl != null
                                        ? Image.network(
                                          _uploadedUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (
                                                context,
                                                error,
                                                stackTrace,
                                              ) => const Icon(
                                                Icons.directions_car_outlined,
                                                size: 80,
                                              ),
                                        )
                                        : Icon(
                                          Icons.directions_car_outlined,
                                          size: 40,
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                        )),
                          )
                          .animate()
                          .fadeIn(duration: 1000.ms, delay: 600.ms)
                          .scale(
                            begin: Offset(0.8, 0.8),
                            end: Offset(1.0, 1.0),
                          ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color:
                                _vehicle!.activo
                                    ? Colors.green.withValues(alpha: 0.1)
                                    : Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  _vehicle!.activo ? Colors.green : Colors.red,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _vehicle!.activo
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color:
                                    _vehicle!.activo
                                        ? Colors.green
                                        : Colors.red,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Estado: ${_vehicle!.activo ? 'Activo' : 'Inactivo'}',
                                style: AppTextStyles.interBody.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 800.ms, delay: 800.ms)
                        .slideY(begin: 0.3, end: 0),
                    const SizedBox(height: 24),
                    if (_isEditing)
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 56,
                              child: ElevatedButton(
                                onPressed: viewModel.isLoading ? null : _save,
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
                                child: Text(
                                  'Guardar',
                                  style: AppTextStyles.poppinsButton.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 56,
                              child: OutlinedButton(
                                onPressed:
                                    viewModel.isLoading
                                        ? null
                                        : () =>
                                            setState(() => _isEditing = false),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      Theme.of(context).primaryColor,
                                  side: BorderSide(
                                    color: Theme.of(context).primaryColor,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Text(
                                  'Cancelar',
                                  style: AppTextStyles.poppinsButton.copyWith(
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () => setState(() => _isEditing = true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            disabledBackgroundColor: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                            shadowColor: Theme.of(
                              context,
                            ).primaryColor.withValues(alpha: 0.3),
                          ),
                          child: Text(
                            'Editar',
                            style: AppTextStyles.poppinsButton.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildInputField() {
    return TextFormField(
      controller: _plateController,
      style: AppTextStyles.poppinsHeading3.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).primaryColor,
            width: 2,
          ),
        ),
        hintText: 'Ej: ABC-123',
        hintStyle: AppTextStyles.interBodySmall.copyWith(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    ).animate().fadeIn(duration: 600.ms).slideX(begin: 0.3, end: 0);
  }
}
