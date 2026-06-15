import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';

/// ConfirmationDialog
/// ------------------
/// Diálogo reutilizable para confirmar acciones, como cerrar sesión.
/// Permite personalizar título, mensaje y botones.
/// Devuelve true si el usuario confirma, false si cancela.
class ConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback onConfirm; // Acción a ejecutar al confirmar
  final VoidCallback? onCancel;
  final Color? confirmButtonColor;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmText,
    required this.cancelText,
    required this.onConfirm,
    this.onCancel,
    this.confirmButtonColor,
  });

  /// Método estático para mostrar el diálogo de logout fácilmente

  static Future<bool?> showLogoutDialog(
    BuildContext context,
    VoidCallback onConfirm,
  ) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // El usuario no puede cerrar tocando fuera
      builder:
          (context) => ConfirmationDialog(
            title: AppStrings.logoutTitle,
            message: AppStrings.logoutMessage,
            confirmText: AppStrings.logoutConfirm,
            cancelText: AppStrings.logoutCancel,
            confirmButtonColor: null, // Usar el color del tema
            onConfirm: onConfirm,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor:
          Theme.of(context).dialogTheme.backgroundColor ??
          Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: const EdgeInsets.all(24),
      title: Column(
        children: [
          // Icono de pregunta atractivo
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.help_outline_rounded,
              size: 30,
              color: Theme.of(context).primaryColor,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: AppTextStyles.poppinsHeading3.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      content: Text(
        message,
        style: AppTextStyles.interBody.copyWith(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
        ),
        textAlign: TextAlign.center,
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              // Botón de cancelar mejorado
              Expanded(
                child: OutlinedButton(
                  onPressed: onCancel ?? () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.outline.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    cancelText,
                    style: AppTextStyles.poppinsButton.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Botón de confirmar mejorado
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    // Primero ejecutar la acción de confirmación
                    onConfirm();
                    // Luego cerrar el diálogo
                    Navigator.of(context).pop(true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        confirmButtonColor ?? Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  child: Text(
                    confirmText,
                    style: AppTextStyles.poppinsButton.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
