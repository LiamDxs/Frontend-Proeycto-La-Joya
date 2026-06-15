import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_colors.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/theme/app_theme.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:joya_express/shared/widgets/index.dart';
import 'package:provider/provider.dart';
import '../widgets/custom_text_field.dart';
import 'package:joya_express/data/services/websocket_service.dart';
import 'package:joya_express/core/di/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:joya_express/presentation/widgets/connection_error_banner.dart';
// ✅ NUEVO: Import para auto-refresh de tokens de pasajero
import 'package:joya_express/data/services/passenger_auth_refresh_service.dart';
import 'package:joya_express/data/services/auth_refresh_service.dart'; // ✅ Para detener refresh de conductor

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Controladores para los campos de texto
  final TextEditingController _numberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Variables para manejar el estado de validación
  String? _numberError;
  String? _passwordError;
  bool _isLoading = false;

  // Variables para controlar cuándo mostrar validación
  bool _numberTouched = false;
  bool _passwordTouched = false;

  // Getters para validar campos en tiempo real
  bool get isNumberValid => _numberController.text.length == 9;
  bool get isPasswordValid => _passwordController.text.length >= 6;
  bool get isFormValid => isNumberValid && isPasswordValid;

  // Getters para determinar cuándo mostrar errores
  bool get shouldShowNumberError => _numberTouched && _numberError != null;
  bool get shouldShowPasswordError =>
      _passwordTouched && _passwordError != null;

  @override
  void dispose() {
    // Liberar recursos de los controladores
    _numberController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Navegar a la pantalla de recuperación de contraseña
  void _goToForgotPassword() {
    Navigator.pushNamed(context, '/forgot-password');
  }

  // Marcar campo como tocado cuando el usuario interactúa
  void _onNumberFocusChange(bool hasFocus) {
    if (!hasFocus && !_numberTouched) {
      setState(() {
        _numberTouched = true;
      });
      _validateNumber(_numberController.text);
    }
  }

  void _onPasswordFocusChange(bool hasFocus) {
    if (!hasFocus && !_passwordTouched) {
      setState(() {
        _passwordTouched = true;
      });
      _validatePassword(_passwordController.text);
    }
  }

  // Validar el campo de número de teléfono
  void _validateNumber(String value) {
    setState(() {
      _numberTouched = true; // ← Marca como tocado al escribir
      if (value.isEmpty) {
        _numberError = AppStrings.phoneRequired;
      } else if (value.length != 9) {
        _numberError = AppStrings.invalidPhone;
      } else {
        _numberError = null;
      }
    });
  }

  // Validar el campo de contraseña
  void _validatePassword(String value) {
    setState(() {
      _passwordTouched = true; // ← Marca como tocado al escribir
      if (value.isEmpty) {
        _passwordError = AppStrings.passwordRequired;
      } else if (value.length < 6) {
        _passwordError = AppStrings.passwordTooShort;
      } else {
        _passwordError = null;
      }
    });
  }

  // Lógica de inicio de sesión
  void _login(AuthViewModel authViewModel) async {
    // Marcar todos los campos como tocados para mostrar errores
    setState(() {
      _numberTouched = true;
      _passwordTouched = true;
    });

    // Validar campos antes de proceder
    _validateNumber(_numberController.text);
    _validatePassword(_passwordController.text);

    // Solo proceder si el formulario es válido
    if (!isFormValid || shouldShowNumberError || shouldShowPasswordError) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final loginData = await authViewModel.login(
        _numberController.text,
        _passwordController.text,
      );

      if (mounted) {
        if (loginData != null) {
          final userId = loginData['userId'];
          final token = loginData['token'];

          if (userId != null && token != null) {
            print('✅ Login exitoso. Conectando al WebSocket como pasajero...');

            // ✅ NUEVO: Guardar user_id para reconexión de WebSocket
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('user_id', userId);

            final webSocketService = sl<WebSocketService>();
            await webSocketService.connectPassenger(userId, token);
            print('🔌 WebSocket del pasajero conectado.');

            // ✅ NUEVO: Iniciar auto-refresh de tokens para pasajero
            // y detener el de conductor para evitar conflictos
            // Esto asegura que el token se renueve antes de expirar
            // y que el WebSocket se reconecte con el token fresco
            AuthRefreshService.instance
                .stopAutoRefresh(); // ⚠️ Detener refresh de conductor
            PassengerAuthRefreshService.instance.startAutoRefresh();
            print('🔄 Auto-refresh de tokens de pasajero iniciado');
          } else {
            print('❌ Error: Datos de sesión incompletos tras el login.');
          }

          // Mostrar notificación de éxito y navegar
          NotificationService.showSuccess('¡Bienvenido a Joya Express!');
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
        } else {
          // Mostrar notificación de error elegante
          NotificationService.showError(
            authViewModel.errorMessage ?? AppStrings.invalidCredentials,
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Inicializar el servicio de notificaciones
    NotificationService.init(context);

    // Obtener el ViewModel de autenticación
    final authViewModel = Provider.of<AuthViewModel>(context);
    // Escuchar los cambios en el estado del ViewModel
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
      body: Column(
        children: [
          // Banner de error (si existe)
          ConnectionErrorBanner(
            errorMessage: authViewModel.errorMessage,
            onRetry: () {
              // Limpiar error y permitir reintentar
              authViewModel.clearError();
            },
            onDismiss: () {
              authViewModel.clearError();
            },
          ),

          // Contenido principal
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),

                  // Título de la pantalla usando constante y estilo predefinido
                  Text(
                        AppStrings.loginTitle,
                        style: AppTextStyles.poppinsHeading2.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      )
                      .animate()
                      .fadeIn(delay: const Duration(milliseconds: 100))
                      .slideY(begin: -0.2, end: 0),
                  const SizedBox(height: 24),

                  // Campo de número de teléfono con validación suave
                  Focus(
                        onFocusChange: _onNumberFocusChange,
                        child: CustomTextField(
                          hintText: AppStrings.phoneNumber,
                          controller: _numberController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          onChanged: _validateNumber,
                          errorText:
                              shouldShowNumberError ? _numberError : null,
                          isValid: !shouldShowNumberError,
                          prefixIcon: Icon(
                            Icons.phone_outlined,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      )
                      .animate()
                      .fadeIn(delay: const Duration(milliseconds: 200))
                      .slideX(begin: -0.2, end: 0),
                  const SizedBox(height: 16),

                  // Campo de contraseña con validación suave
                  Focus(
                        onFocusChange: _onPasswordFocusChange,
                        child: CustomTextField(
                          hintText: AppStrings.password,
                          controller: _passwordController,
                          obscureText: true,
                          showVisibilityToggle: true,
                          onChanged: _validatePassword,
                          errorText:
                              shouldShowPasswordError ? _passwordError : null,
                          isValid: !shouldShowPasswordError,
                          prefixIcon: Icon(
                            Icons.lock_outline,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      )
                      .animate()
                      .fadeIn(delay: const Duration(milliseconds: 300))
                      .slideX(begin: 0.2, end: 0),
                  const SizedBox(height: 8),

                  // Enlace para recuperar contraseña
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.secondary,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: _goToForgotPassword,
                        child: Text(
                          AppStrings.forgotPassword,
                          style: AppTextStyles.interLink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Botón de inicio de sesión con animaciones elegantes
                  AnimatedButton(
                        text: AppStrings.loginButton,
                        icon: Icons.login_outlined,
                        onPressed:
                            isFormValid ? () => _login(authViewModel) : null,
                        isEnabled: isFormValid,
                        isLoading: _isLoading,
                        useGradient: true,
                        gradientColors: [
                          Theme.of(context).primaryColor,
                          Theme.of(context).primaryColorDark,
                        ],
                      )
                      .animate()
                      .fadeIn(delay: const Duration(milliseconds: 400))
                      .slideY(
                        begin: 0.3,
                        end: 0,
                        duration: const Duration(milliseconds: 500),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
