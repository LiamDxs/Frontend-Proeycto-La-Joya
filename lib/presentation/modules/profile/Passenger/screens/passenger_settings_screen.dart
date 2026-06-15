import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/routes/app_routes.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:provider/provider.dart';

/// Pantalla de configuración para pasajeros.
class PassengerSettingsScreen extends StatefulWidget {
  const PassengerSettingsScreen({super.key});

  @override
  State<PassengerSettingsScreen> createState() =>
      _PassengerSettingsScreenState();
}

class _PassengerSettingsScreenState extends State<PassengerSettingsScreen> {
  bool _notificationsEnabled = true;
  bool _shareLocation = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color: Theme.of(context).colorScheme.onSurface,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Configuración',
          style: AppTextStyles.poppinsHeading3.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Sección de configuraciones
          _buildSectionTitle('Preferencias'),
          const SizedBox(height: 16),

          _buildSwitchTile(
            title: 'Recibir notificaciones',
            subtitle: 'Recibe alertas sobre tus viajes',
            value: _notificationsEnabled,
            onChanged: (v) => setState(() => _notificationsEnabled = v),
            icon: Icons.notifications_outlined,
          ).animate(delay: 100.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 8),

          _buildSwitchTile(
            title: 'Compartir ubicación',
            subtitle: 'Permite que el conductor te encuentre fácilmente',
            value: _shareLocation,
            onChanged: (v) => setState(() => _shareLocation = v),
            icon: Icons.location_on_outlined,
          ).animate(delay: 200.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 32),
          _buildSectionTitle('Cuenta'),
          const SizedBox(height: 16),
          _buildListTile(
            icon: Icons.description_outlined,
            title: 'Términos y condiciones',
            subtitle: 'Lee nuestros términos de servicio',
            onTap:
                () => NotificationService.showInfo(
                  'Términos y condiciones - Próximamente',
                ),
          ).animate(delay: 300.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 8),

          _buildListTile(
            icon: Icons.info_outline,
            title: 'Versión 1.0.0',
            subtitle: 'Información de la aplicación',
          ).animate(delay: 400.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),

          const SizedBox(height: 24),
          Divider(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),

          _buildListTile(
            icon: Icons.logout,
            title: 'Cerrar sesión',
            subtitle: 'Salir de tu cuenta',
            isDestructive: true,
            onTap: () => _showLogoutDialog(),
          ).animate(delay: 500.ms).fadeIn(duration: 500.ms).slideX(begin: 0.3),
        ],
      ),
    );
  }

  /// Construye un título de sección
  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: AppTextStyles.poppinsHeading3.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
      ),
    );
  }

  /// Construye un SwitchListTile personalizado
  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeColor: Colors.grey[600], // Solo el circulito gris
        activeTrackColor:
            Theme.of(context).primaryColor, // Track mantiene color primario
        inactiveThumbColor: Colors.grey[400], // Circulito inactivo gris
        inactiveTrackColor: Colors.grey[600], // Track inactivo gris oscuro
        secondary: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Theme.of(context).primaryColor, size: 20),
        ),
        title: Text(
          title,
          style: AppTextStyles.interBody.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.interCaption.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }

  /// Construye un ListTile personalizado
  Widget _buildListTile({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    bool isDestructive = false,
  }) {
    final color =
        isDestructive
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.onSurface;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              isDestructive
                  ? Theme.of(context).colorScheme.error.withValues(alpha: 0.3)
                  : Theme.of(
                    context,
                  ).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color:
                isDestructive
                    ? Theme.of(context).colorScheme.error.withValues(alpha: 0.1)
                    : Theme.of(context).primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color:
                isDestructive
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).primaryColor,
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: AppTextStyles.interBody.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle:
            subtitle != null
                ? Text(
                  subtitle,
                  style: AppTextStyles.interCaption.copyWith(
                    color: color.withValues(alpha: 0.7),
                  ),
                )
                : null,
        trailing:
            onTap != null
                ? Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5))
                : null,
      ),
    );
  }

  /// Muestra el diálogo de logout con AwesomeDialog
  void _showLogoutDialog() {
    final authViewModel = context.read<AuthViewModel>();

    AwesomeDialog(
      context: context,
      dialogType: DialogType.question,
      animType: AnimType.scale,
      title: '¿Cerrar sesión?',
      desc: '¿Estás seguro de que deseas cerrar sesión?',
      btnCancelText: 'Cancelar',
      btnOkText: 'Cerrar sesión',
      btnCancelOnPress: () {
        // Solo cerrar el diálogo
      },
      btnOkOnPress: () async {
        try {
          await authViewModel.logout();
          if (context.mounted) {
            Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.welcome,
              (route) => false,
            );
          }
        } catch (e) {
          if (context.mounted) {
            NotificationService.showError('Error al cerrar sesión: $e');
          }
        }
      },
      dialogBackgroundColor: Theme.of(context).colorScheme.surface,
      titleTextStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
        fontSize: 14,
      ),
      btnCancelColor: Theme.of(context).colorScheme.outline,
      btnOkColor: Theme.of(context).colorScheme.error,
    ).show();
  }
}
