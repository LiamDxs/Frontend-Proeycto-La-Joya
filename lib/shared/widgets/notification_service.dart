import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/error_message_helper.dart';

/// Servicio de notificaciones unificado
/// Utiliza fluttertoast para notificaciones rápidas y awesome_dialog para diálogos importantes
class NotificationService {
  static final FToast _fToast = FToast();

  /// Inicializar el servicio con el contexto
  static void init(BuildContext context) {
    _fToast.init(context);
  }

  /// Toast de éxito
  static void showSuccess(String message, {int duration = 2}) {
    Fluttertoast.cancel();
    Fluttertoast.showToast(
      msg: message,
      toastLength: duration > 3 ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT,
      gravity: ToastGravity.TOP,
      timeInSecForIosWeb: duration,
      backgroundColor: Colors.green.shade600,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  /// Toast de error
  static void showError(String message, {int duration = 3}) {
    Fluttertoast.cancel();
    Fluttertoast.showToast(
      msg: message,
      toastLength: duration > 3 ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT,
      gravity: ToastGravity.TOP,
      timeInSecForIosWeb: duration,
      backgroundColor: AppTheme.primaryRed,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  /// Toast de error a partir de una excepción
  static void showErrorFromException(dynamic error, {int duration = 3}) {
    showError(ErrorMessageHelper.getUserFriendlyMessage(error), duration: duration);
  }

  /// Toast de información
  static void showInfo(String message, {int duration = 3}) {
    Fluttertoast.cancel();
    Fluttertoast.showToast(
      msg: message,
      toastLength: duration > 3 ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT,
      gravity: ToastGravity.CENTER,
      timeInSecForIosWeb: duration,
      backgroundColor: Colors.blue.shade600,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  /// Toast de advertencia
  static void showWarning(String message, {int duration = 3}) {
    Fluttertoast.cancel();
    Fluttertoast.showToast(
      msg: message,
      toastLength: duration > 3 ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT,
      gravity: ToastGravity.TOP,
      timeInSecForIosWeb: duration,
      backgroundColor: Colors.orange.shade600,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  /// Toast personalizado con widget
  static void showCustomToast(Widget toast, {int duration = 3}) {
    _fToast.showToast(
      child: toast,
      gravity: ToastGravity.TOP,
      toastDuration: Duration(seconds: duration),
    );
  }

  /// Diálogo de confirmación elegante
  static Future<bool?> showConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Confirmar',
    String cancelText = 'Cancelar',
    DialogType dialogType = DialogType.question,
  }) async {
    // Pequeño delay para asegurar que el contexto esté estable
    await Future.delayed(const Duration(milliseconds: 50));

    if (!context.mounted) return null;

    return await AwesomeDialog(
      context: context,
      dialogType: dialogType,
      animType: AnimType.scale,
      title: title,
      desc: message,
      btnOkText: confirmText,
      btnCancelText: cancelText,
      btnOkColor: AppTheme.primaryRed,
      btnCancelColor: Colors.grey,
      btnOkOnPress: () {
        // AwesomeDialog automáticamente cierra y retorna true
      },
      btnCancelOnPress: () {
        // AwesomeDialog automáticamente cierra y retorna false
      },
      dialogBackgroundColor: AppTheme.darkSurface,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: const TextStyle(color: Colors.white70, fontSize: 14),
    ).show();
  }

  /// Diálogo de éxito
  static Future<void> showSuccessDialog(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'Entendido',
  }) async {
    await AwesomeDialog(
      context: context,
      dialogType: DialogType.success,
      animType: AnimType.bottomSlide,
      title: title,
      desc: message,
      btnOkText: buttonText,
      btnOkColor: Colors.green,
      btnOkOnPress: () {},
      dialogBackgroundColor: AppTheme.darkSurface,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: const TextStyle(color: Colors.white70, fontSize: 14),
    ).show();
  }

  /// Diálogo de error
  static Future<void> showErrorDialog(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'Entendido',
  }) async {
    await AwesomeDialog(
      context: context,
      dialogType: DialogType.error,
      animType: AnimType.scale,
      title: title,
      desc: message,
      btnOkText: buttonText,
      btnOkColor: AppTheme.primaryRed,
      btnOkOnPress: () {},
      dialogBackgroundColor: AppTheme.darkSurface,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: const TextStyle(color: Colors.white70, fontSize: 14),
    ).show();
  }

  /// Diálogo de información
  static Future<void> showInfoDialog(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'Entendido',
  }) async {
    await AwesomeDialog(
      context: context,
      dialogType: DialogType.info,
      animType: AnimType.leftSlide,
      title: title,
      desc: message,
      btnOkText: buttonText,
      btnOkColor: Colors.blue,
      btnOkOnPress: () {},
      dialogBackgroundColor: AppTheme.darkSurface,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      descTextStyle: const TextStyle(color: Colors.white70, fontSize: 14),
    ).show();
  }

  /// Toast personalizado para viajes
  static void showRideNotification(String message, {bool isSuccess = true}) {
    final toast =
        Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                gradient: isSuccess ? AppTheme.primaryGradient : null,
                color: isSuccess ? null : AppTheme.primaryRed,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: (isSuccess ? AppTheme.primaryRed : Colors.red)
                        .withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSuccess ? Icons.check_circle : Icons.error,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            )
            .animate()
            .slideY(
              begin: -1,
              end: 0,
              duration: const Duration(milliseconds: 300),
            )
            .fadeIn();

    showCustomToast(toast);
  }

  /// Cancelar todos los toasts
  static void cancelAllToasts() {
    _fToast.removeCustomToast();
    Fluttertoast.cancel();
  }
}

/// Widget de notificación in-app personalizada
class InAppNotification extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final VoidCallback? onDismiss;

  const InAppNotification({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
    this.onTap,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.darkSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color, width: 1),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.2),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDismiss != null)
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, color: Colors.white54),
                ),
            ],
          ),
        )
        .animate()
        .slideX(begin: 1, end: 0, duration: const Duration(milliseconds: 300))
        .fadeIn();
  }
}
