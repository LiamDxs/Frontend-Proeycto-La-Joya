import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/core/constants/drawer_strings.dart';
import 'package:joya_express/core/theme/app_theme.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/routes/app_routes.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:joya_express/shared/widgets/custom_drawer_header.dart';
import 'package:joya_express/shared/widgets/drawer_menu_item.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:provider/provider.dart';
import '../screens/payment_methods_screen.dart';

/// AppDrawer
/// ---------
/// Widget que representa el Drawer lateral de la aplicación.
/// Muestra la información del usuario en la cabecera y una lista de opciones de menú.
/// Permite navegar a diferentes secciones y cerrar sesión.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    // Inicializar servicio de notificaciones
    NotificationService.init(context);

    return SizedBox(
      width:
          MediaQuery.of(context).size.width *
          0.75, // 75% del ancho de la pantalla
      child: Drawer(
        backgroundColor: AppTheme.darkSurface,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppTheme.darkSurface, AppTheme.darkBackground],
            ),
          ),
          child: Column(
            children: [
              // Cabecera del Drawer con información del usuario (foto, nombre, teléfono)
              Consumer<AuthViewModel>(
                builder: (context, authViewModel, child) {
                  return CustomDrawerHeader(user: authViewModel.currentUser)
                      .animate()
                      .fadeIn(duration: const Duration(milliseconds: 300))
                      .slideY(begin: -0.3, end: 0);
                },
              ),

              // Espaciado
              const SizedBox(height: 20),

              // Opciones del menú
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    // Opción: Perfil
                    DrawerMenuItem(
                      icon: Icons.person_outline,
                      title: DrawerStrings.drawerProfile,
                      onTap: () => _navigateToProfile(context),
                    ),
                    const SizedBox(height: 8),
                    // Opción: Métodos de pago
                    DrawerMenuItem(
                      icon: Icons.payment_outlined,
                      title: DrawerStrings.drawerPaymentMethods,
                      onTap: () => _navigateToPaymentMethods(context),
                    ),
                    // Opción: Historial
                    const SizedBox(height: 8),
                    DrawerMenuItem(
                      icon: Icons.history_outlined,
                      title: DrawerStrings.drawerHistory,
                      onTap: () => _navigateToHistory(context),
                    ),
                    // Opción: Configuración
                    const SizedBox(height: 8),
                    DrawerMenuItem(
                      icon: Icons.settings_outlined,
                      title: DrawerStrings.drawerConfiguration,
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
                      title: DrawerStrings.drawerLogout,
                      iconColor: Theme.of(context).primaryColor,
                      textColor: Theme.of(context).primaryColor,
                      onTap: () => _showLogoutDialog(context),
                    ),
                    // Botón: Cambiar a modo conductor
                    const SizedBox(height: 8),
                    DrawerMenuItem(
                      icon: Icons.directions_car_filled_outlined,
                      title: DrawerStrings.drawerSwitchToDriver,
                      iconColor: Theme.of(context).colorScheme.secondary,
                      textColor: Theme.of(context).colorScheme.secondary,
                      onTap: () {
                        Navigator.pop(context); // Cierra el Drawer
                        Navigator.pushNamed(context, AppRoutes.driverLogin);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Navega a la pantalla de perfil del usuario
  void _navigateToProfile(BuildContext context) {
    Navigator.pop(context); // Cerrar drawer
    Navigator.pushNamed(context, '/profile');
  }

  /// Navega a métodos de pago (aún no implementado, muestra mensaje)

  void _navigateToPaymentMethods(BuildContext context) {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PaymentMethodsScreen()),
    );
  }

  /// Navega al historial

  void _navigateToHistory(BuildContext context) {
    Navigator.pop(context);
    Navigator.pushNamed(context, AppRoutes.history);
  }

  /// Navega a configuración

  void _navigateToConfiguration(BuildContext context) {
    Navigator.pop(context);
    Navigator.pushNamed(context, AppRoutes.passengerSettings);
  }

  /// Muestra el diálogo de confirmación para cerrar sesión

  void _showLogoutDialog(BuildContext context) async {
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);

    // Obtener el contexto del root navigator antes de cerrar el drawer
    final rootContext = Navigator.of(context, rootNavigator: true).context;

    // Cerrar el drawer primero
    Navigator.pop(context);

    // Esperar un frame para que el drawer se cierre completamente
    await Future.delayed(const Duration(milliseconds: 100));

    // Verificar que el contexto sigue siendo válido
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
          await authViewModel.logout();

          // Mostrar notificación de éxito
          NotificationService.showSuccess('Sesión cerrada correctamente');

          // Espera un frame para asegurar que todo está cerrado
          await Future.delayed(const Duration(milliseconds: 100));

          // Usa el contexto del root para navegar
          if (rootContext.mounted) {
            Navigator.of(
              rootContext,
              rootNavigator: true,
            ).pushNamedAndRemoveUntil(AppRoutes.welcome, (route) => false);
          }
        } catch (e) {
          // Mostrar error si algo sale mal
          NotificationService.showError('Error al cerrar sesión: $e');
        }
      },
      // Personalización para tema oscuro
      dialogBackgroundColor: Theme.of(rootContext).colorScheme.surface,
      titleTextStyle: TextStyle(
        color: Theme.of(rootContext).colorScheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: TextStyle(
        color: Theme.of(
          rootContext,
        ).colorScheme.onSurface.withValues(alpha: 0.8),
        fontSize: 16,
      ),
      btnCancelColor: Theme.of(rootContext).colorScheme.outline,
      btnOkColor: Theme.of(rootContext).primaryColor,
    ).show();
  }

  // /// Realiza el logout y navega a la pantalla de login
  // void _performLogout(BuildContext context) {
  //   final authViewModel = Provider.of<AuthViewModel>(context, listen: false);
  //   authViewModel.logout().then((_) {
  //     // Navegar al login y limpiar el stack
  //     Navigator.pushNamedAndRemoveUntil(
  //       context,
  //       '/login',
  //       (route) => false,
  //     );
  //   });
  // }
}
