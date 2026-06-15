import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as legacy_provider;
import '../viewmodels/driver_settings_viewmodel.dart';
import '../viewmodels/driver_auth_viewmodel.dart';
import '../../../../../core/constants/app_text_styles.dart';
import '../../../../../shared/widgets/index.dart';

/// DriverSettingsScreen
/// -------------------
/// Pantalla de configuración LOCAL para conductores
/// Configuración guardada en SharedPreferences (no en BD)
class DriverSettingsScreen extends ConsumerWidget {
  const DriverSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return legacy_provider.ChangeNotifierProvider(
      create:
          (_) => DriverSettingsViewModel(
            legacy_provider.Provider.of<DriverAuthViewModel>(
              context,
              listen: false,
            ),
          )..init(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            "Configuración",
            style: AppTextStyles.poppinsHeading2.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          elevation: 0,
        ),
        body: legacy_provider.Consumer<DriverSettingsViewModel>(
          builder: (context, viewModel, _) {
            if (viewModel.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Radio de búsqueda
                  _buildRadiusSection(viewModel),
                  const SizedBox(height: 24),

                  // Ordenamiento
                  _buildSortingSection(viewModel),
                  const SizedBox(height: 24),

                  // Filtros
                  _buildFiltersSection(viewModel),
                  const SizedBox(height: 32),

                  // Botón guardar
                  if (viewModel.hasChanges)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _saveSettings(context, viewModel),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          "Guardar Configuración",
                          style: AppTextStyles.poppinsButton.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRadiusSection(DriverSettingsViewModel viewModel) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder:
                  (context) => Text(
                    "📍 Radio de Búsqueda",
                    style: AppTextStyles.poppinsHeading3.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
            ),
            const SizedBox(height: 8),
            Builder(
              builder:
                  (context) => Text(
                    "Distancia máxima para recibir solicitudes",
                    style: AppTextStyles.interBodySmall.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
            ),
            const SizedBox(height: 16),

            // Slider
            Row(
              children: [
                Builder(
                  builder:
                      (context) => Text(
                        "${viewModel.searchRadiusKm.toStringAsFixed(1)} km",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                ),
                Expanded(
                  child: Builder(
                    builder:
                        (context) => Slider(
                          value: viewModel.searchRadiusKm,
                          min: 0.5,
                          max: 5.0,
                          divisions: 18,
                          activeColor: Theme.of(context).primaryColor,
                          onChanged: viewModel.setSearchRadius,
                        ),
                  ),
                ),
                Builder(
                  builder:
                      (context) => Text(
                        "5.0 km",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                ),
              ],
            ),

            // Opciones rápidas
            Builder(
              builder:
                  (context) => Wrap(
                    spacing: 8,
                    children:
                        [0.5, 1.0, 1.5, 2.0, 3.0].map((radius) {
                          final isSelected =
                              (viewModel.searchRadiusKm - radius).abs() < 0.1;
                          return FilterChip(
                            label: Text("${radius.toStringAsFixed(1)} km"),
                            selected: isSelected,
                            onSelected:
                                (_) => viewModel.setSearchRadius(radius),
                            selectedColor: Theme.of(
                              context,
                            ).primaryColor.withValues(alpha: 0.2),
                            checkmarkColor: Theme.of(context).primaryColor,
                          );
                        }).toList(),
                  ),
            ),

            const SizedBox(height: 8),
            Builder(
              builder:
                  (context) => Text(
                    "≈ ${_getDistanceDescription(viewModel.searchRadiusKm)}",
                    style: AppTextStyles.interCaption.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortingSection(DriverSettingsViewModel viewModel) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder:
                  (context) => Text(
                    "🔄 Ordenar Solicitudes Por",
                    style: AppTextStyles.poppinsHeading3.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
            ),
            const SizedBox(height: 16),
            ...SortOption.values.map((option) {
              return Builder(
                builder:
                    (context) => RadioListTile<SortOption>(
                      title: Text(
                        _getSortOptionTitle(option),
                        style: AppTextStyles.interBody.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        _getSortOptionDescription(option),
                        style: AppTextStyles.interBodySmall.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      value: option,
                      groupValue: viewModel.sortOption,
                      activeColor: Theme.of(context).primaryColor,
                      onChanged: viewModel.setSortOption,
                      contentPadding: EdgeInsets.zero,
                    ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersSection(DriverSettingsViewModel viewModel) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder:
                  (context) => Text(
                    "🔍 Filtros",
                    style: AppTextStyles.poppinsHeading3.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
            ),
            const SizedBox(height: 16),

            // Filtro por precio mínimo
            Builder(
              builder:
                  (context) => SwitchListTile(
                    title: Text(
                      "Solo solicitudes con precio mínimo",
                      style: AppTextStyles.interBody.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      "Filtrar por debajo de S/. ${viewModel.minPrice.toStringAsFixed(1)}",
                      style: AppTextStyles.interBodySmall.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    value: viewModel.filterByMinPrice,
                    activeColor: Colors.grey,
                    onChanged: viewModel.setFilterByMinPrice,
                    contentPadding: EdgeInsets.zero,
                  ),
            ),

            if (viewModel.filterByMinPrice) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Builder(
                    builder:
                        (context) => Text(
                          "S/. ${viewModel.minPrice.toStringAsFixed(1)}",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                  ),
                  Expanded(
                    child: Builder(
                      builder:
                          (context) => Slider(
                            value: viewModel.minPrice,
                            min: 3.0,
                            max: 20.0,
                            divisions: 34,
                            activeColor: Theme.of(context).primaryColor,
                            onChanged: viewModel.setMinPrice,
                          ),
                    ),
                  ),
                  Builder(
                    builder:
                        (context) => Text(
                          "S/. 20.0",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                  ),
                ],
              ),
            ],

            const Divider(),

            // Notificaciones sonoras
            Builder(
              builder:
                  (context) => SwitchListTile(
                    title: Text(
                      "Notificaciones sonoras",
                      style: AppTextStyles.interBody.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      "Reproducir sonido al recibir solicitudes",
                      style: AppTextStyles.interBodySmall.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    value: viewModel.soundNotifications,
                    activeColor: Colors.grey,
                    onChanged: viewModel.setSoundNotifications,
                    contentPadding: EdgeInsets.zero,
                  ),
            ),

            // Compartir ubicación
            Builder(
              builder:
                  (context) => SwitchListTile(
                    title: Text(
                      "Compartir ubicación en tiempo real",
                      style: AppTextStyles.interBody.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      "Enviar tu ubicación al servidor continuamente",
                      style: AppTextStyles.interBodySmall.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    value: viewModel.shareLocation,
                    activeColor: Colors.grey,
                    onChanged: viewModel.setShareLocation,
                    contentPadding: EdgeInsets.zero,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  String _getDistanceDescription(double km) {
    if (km <= 0.5) return "4-5 cuadras";
    if (km <= 1.0) return "8-10 cuadras";
    if (km <= 1.5) return "12-15 cuadras";
    if (km <= 2.0) return "16-20 cuadras";
    if (km <= 3.0) return "24-30 cuadras";
    return "área amplia";
  }

  String _getSortOptionTitle(SortOption option) {
    switch (option) {
      case SortOption.distance:
        return "🎯 Cercanía";
      case SortOption.price:
        return "💰 Precio";
      case SortOption.time:
        return "⏰ Tiempo de solicitud";
    }
  }

  String _getSortOptionDescription(SortOption option) {
    switch (option) {
      case SortOption.distance:
        return "Mostrar primero las solicitudes más cercanas";
      case SortOption.price:
        return "Mostrar primero las solicitudes con mejor precio";
      case SortOption.time:
        return "Mostrar primero las solicitudes más recientes";
    }
  }

  void _saveSettings(
    BuildContext context,
    DriverSettingsViewModel viewModel,
  ) async {
    final success = await viewModel.saveSettings();

    if (!context.mounted) return;

    if (success) {
      NotificationService.showSuccess("Configuración guardada correctamente");
      Navigator.pop(context);
    } else {
      NotificationService.showError("Error al guardar configuración");
    }
  }
}
