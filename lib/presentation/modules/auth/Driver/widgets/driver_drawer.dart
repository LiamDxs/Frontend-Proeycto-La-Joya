import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/presentation/modules/auth/Driver/viewmodels/driver_auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/auth/Driver/widgets/driver_header_drawer.dart';
import 'package:joya_express/presentation/modules/routes/app_routes.dart';
import 'package:joya_express/shared/widgets/drawer_menu_item.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:provider/provider.dart';

/// DriverDrawer
/// ------------
/// Widget que representa el Drawer lateral de la aplicación para conductores.
/// Muestra la información del conductor en la cabecera y una lista de opciones de menú.
/// Permite navegar a diferentes secciones y cerrar sesión.
class DriverDrawer extends StatelessWidget {
  const DriverDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width:
          MediaQuery.of(context).size.width *
          0.75, // 75% del ancho de la pantalla
      child: Drawer(
        backgroundColor: Theme.of(context).colorScheme.surface,
        child: Column(
          children: [
            // Cabecera del Drawer con información del conductor
            Consumer<DriverAuthViewModel>(
              builder: (context, driverAuthViewModel, child) {
                return DriverDrawerHeader(
                  driver: driverAuthViewModel.currentDriver,
                );
              },
            ),

            // Espaciado
            const SizedBox(height: 20),
            // Opciones del menú
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  // Opción: Perfil del conductor
                  DrawerMenuItem(
                    icon: Icons.person_outline,
                    title: 'Perfil',
                    onTap: () => _navigateToProfile(context),
                  ),
                  const SizedBox(height: 8),

                  // Opción: Historial de viajes
                  DrawerMenuItem(
                    icon: Icons.history_outlined,
                    title: 'Historial de viajes',
                    onTap: () => _navigateToHistory(context),
                  ),
                  const SizedBox(height: 8),
                  /*
                // Opción: Estadísticas/Ganancias
                DrawerMenuItem(
                  icon: Icons.bar_chart_outlined,
                  title: 'Estadísticas',
                  onTap: () => _navigateToStats(context),
                ),
                const SizedBox(height: 8),
*/

                  // Opción: Vehículo
                  DrawerMenuItem(
                    icon: Icons.directions_car_outlined,
                    title: 'Mi vehículo',
                    onTap: () => _navigateToVehicle(context),
                  ),
                  const SizedBox(height: 8),

                  // Opción: Configuración
                  DrawerMenuItem(
                    icon: Icons.settings_outlined,
                    title: 'Configuración',
                    onTap: () => _navigateToConfiguration(context),
                  ),

                  const SizedBox(height: 20),
                  // Separador Visual
                  Divider(
                    color: Theme.of(
                      context,
                    ).colorScheme.outline.withValues(alpha: 0.3),
                    thickness: 1,
                    indent: 8,
                    endIndent: 8,
                  ),
                  const SizedBox(height: 8),
                  // Opción: Cerrar sesión
                  DrawerMenuItem(
                    icon: Icons.logout_outlined,
                    title: 'Cerrar sesión',
                    iconColor: Theme.of(context).primaryColor,
                    textColor: Theme.of(context).primaryColor,
                    onTap: () => _showLogoutDialog(context),
                  ),

                  // Opción: Cambiar a modo pasajero (si aplica)
                  /*
                const SizedBox(height: 8),
                DrawerMenuItem(
                  icon: Icons.person_outline,
                  title: 'Cambiar a pasajero',
                  iconColor: const Color(0xFF2196F3),
                  textColor: const Color(0xFF2196F3),
                  onTap: () => _switchToPassenger(context),
                ),
                */
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Navega a la pantalla de perfil del conductor
  void _navigateToProfile(BuildContext context) {
    Navigator.pop(context); // Cerrar drawer
    Navigator.pushNamed(context, '/driver-profile');
  }

  /// Navega al historial de viajes
  void _navigateToHistory(BuildContext context) {
    Navigator.pop(context);
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamed(AppRoutes.driverTripHistory);
  }

  /// Navega a información del vehículo
  void _navigateToVehicle(BuildContext context) {
    Navigator.pop(context);
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamed(AppRoutes.driverVehicle);
  }

  /// Navega a configuración
  void _navigateToConfiguration(BuildContext context) {
    Navigator.pop(context);
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamed(AppRoutes.driverSettings);
  }

  /// Muestra el diálogo de confirmación para cerrar sesión
  void _showLogoutDialog(BuildContext context) async {
    // Obtén el DriverAuthViewModel antes de cerrar el Drawer
    final driverAuthViewModel = Provider.of<DriverAuthViewModel>(
      context,
      listen: false,
    );

    final rootContext = Navigator.of(context, rootNavigator: true).context;

    // Guardar los valores del tema antes del delay
    final surfaceColor = Theme.of(rootContext).colorScheme.surface;
    final onSurfaceColor = Theme.of(rootContext).colorScheme.onSurface;
    final outlineColor = Theme.of(rootContext).colorScheme.outline;
    final primaryColor = Theme.of(rootContext).primaryColor;

    // ✨ CERRAR EL DRAWER PRIMERO (igual que en el pasajero)
    Navigator.pop(context);

    // Pequeño delay para que la animación del drawer se complete
    await Future.delayed(const Duration(milliseconds: 200));

    if (!rootContext.mounted) return;

    // Usar AwesomeDialog que se ve más atractivo
    AwesomeDialog(
      context: rootContext,
      dialogType: DialogType.question,
      animType: AnimType.scale,
      title: AppStrings.logoutTitle,
      desc: AppStrings.logoutMessage,
      btnCancelText: AppStrings.logoutCancel,
      btnOkText: AppStrings.logoutConfirm,
      btnCancelOnPress: () {
        // Solo cerrar el diálogo
      },
      btnOkOnPress: () async {
        try {
          await driverAuthViewModel.logout();
          if (rootContext.mounted) {
            Navigator.of(
              rootContext,
            ).pushNamedAndRemoveUntil(AppRoutes.welcome, (route) => false);
          }
        } catch (e) {
          if (rootContext.mounted) {
            NotificationService.showError('No se pudo cerrar sesión. Intenta nuevamente');
          }
        }
      },
      // Personalización para tema oscuro
      dialogBackgroundColor: surfaceColor,
      titleTextStyle: TextStyle(
        color: onSurfaceColor,
        fontSize: 22,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: TextStyle(
        color: onSurfaceColor.withValues(alpha: 0.8),
        fontSize: 16,
      ),
      btnCancelColor: outlineColor,
      btnOkColor: primaryColor,
    ).show();
  }
}
