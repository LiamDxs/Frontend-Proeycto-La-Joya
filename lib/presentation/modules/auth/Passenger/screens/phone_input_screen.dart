import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/widgets/phone_number_input.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

// Pantalla para que el usuario ingrese su número de teléfono

class PhoneInputScreen extends StatefulWidget {
  const PhoneInputScreen({super.key});

  @override
  State<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends State<PhoneInputScreen> {
  final TextEditingController _controller = TextEditingController();
  int _digitCount = 0;

  bool get isValid => _digitCount == 9;

  @override
  void initState() {
    super.initState();
    // Recuperar estado al inicializar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForPersistedState();
    });
  }

  Future<void> _checkForPersistedState() async {
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);
    await authViewModel.initializeFromPersistedState();

    // Si hay un teléfono persistido, prellenar el campo
    if (authViewModel.currentPhone != null) {
      final phone = authViewModel.currentPhone!.replaceFirst('+51', '');
      _controller.text = phone;
      _onPhoneChanged(phone);
    }
  }

  void _onPhoneChanged(String value) {
    // Actualiza el contador de dígitos
    final newCount = value.replaceAll(RegExp(r'[^0-9]'), '').length;
    setState(() {
      _digitCount = newCount;
    });
  }

  Future<void> _onSendCode(AuthViewModel authViewModel) async {
    final success = await authViewModel.sendVerificationCode(_controller.text);
    if (success) {
      // Si hay URL de WhatsApp, redirige
      final whatsappUrl = authViewModel.sendCodeResponse?.whatsapp.url;
      if (whatsappUrl != null) {
        await savePhoneNumber(_controller.text);
        await launchUrl(Uri.parse(whatsappUrl));
      }
      // Luego navega a la pantalla de verificación
      Navigator.pushNamed(
        context,
        '/verify-phone',
        // arguments: {'phoneNumber': _controller.text},
      );
    } else {
      NotificationService.showError(
        authViewModel.errorMessage ?? 'Error al enviar código',
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> savePhoneNumber(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pending_phone', phone);
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = Provider.of<AuthViewModel>(context);
    // Escucha los cambios en el estado del ViewModel
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(
                  AppStrings.enterPhoneTitle,
                  style: AppTextStyles.poppinsHeading2.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 100))
                .slideY(begin: -0.2, end: 0),
            const SizedBox(height: 4),
            Text(
                  AppStrings.phoneSubtitle,
                  style: AppTextStyles.interBodySmall.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 200))
                .slideY(begin: -0.1, end: 0),
            const SizedBox(height: 32),
            // Usamos PhoneNumberInput aquí
            PhoneNumberInput(
                  controller: _controller,
                  onChanged: _onPhoneChanged,
                  enabled: true,
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 300))
                .slideX(begin: -0.2, end: 0),
            const SizedBox(height: 32),
            // Contador grande centrado
            Center(
                  child: Text(
                    '$_digitCount',
                    style: AppTextStyles.poppinsHeading2.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.3),
                      fontSize: 48,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 400))
                .scale(
                  begin: const Offset(0.8, 0.8),
                  end: const Offset(1.0, 1.0),
                ),
            const Spacer(),
            // Botón de envío
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isValid
                          ? Theme.of(context).colorScheme.secondary
                          : Theme.of(context).primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: isValid ? () => _onSendCode(authViewModel) : null,
                child: Text(
                  AppStrings.sendCode,
                  style: AppTextStyles.poppinsButton.copyWith(
                    color:
                        isValid
                            ? Theme.of(context).colorScheme.onSecondary
                            : Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
