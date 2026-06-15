import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/data/services/auth_persistence_service.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:provider/provider.dart';
import '../widgets/verification_code_input.dart';
import '../widgets/custom_button.dart';
import 'package:joya_express/shared/widgets/notification_service.dart';

class VerifyPhoneScreen extends StatefulWidget {
  // CAMBIO: Hacer phoneNumber opcional
  final String? phoneNumber;
  const VerifyPhoneScreen({super.key, this.phoneNumber});

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  String _code = '';
  int _seconds = 60;
  String _formattedPhone = '';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _startTimer();

    // Inicializar después del build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPhoneNumber();
    });
  }

  Future<void> _loadPhoneNumber() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authViewModel = Provider.of<AuthViewModel>(context, listen: false);

      // Inicializar ViewModel desde persistencia
      await authViewModel.initializeFromPersistedState();

      String? phoneToUse;

      // Prioridad: parámetro de navegación > ViewModel > persistencia directa
      if (widget.phoneNumber != null && widget.phoneNumber!.isNotEmpty) {
        phoneToUse = widget.phoneNumber;
        print('VerifyPhone - Usando teléfono del parámetro: $phoneToUse');
      } else if (authViewModel.currentPhone != null) {
        phoneToUse = authViewModel.currentPhone!.replaceFirst('+51', '');
        print('VerifyPhone - Usando teléfono del ViewModel: $phoneToUse');
      } else {
        // Último recurso: buscar directamente en SharedPreferences
        final authState = await AuthPersistenceService.getAuthFlowState();
        if (authState['phoneNumber'] != null) {
          phoneToUse = authState['phoneNumber']!.replaceFirst('+51', '');
          print('VerifyPhone - Usando teléfono de persistencia: $phoneToUse');
        }
      }

      if (mounted) {
        setState(() {
          if (phoneToUse != null) {
            _formattedPhone = '+51 $phoneToUse';
          } else {
            _formattedPhone = 'Número no disponible';
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      print('VerifyPhone - Error cargando teléfono: $e');
      if (mounted) {
        setState(() {
          _formattedPhone = 'Error cargando número';
          _isLoading = false;
        });
      }
    }
  }

  void _startTimer() {
    _seconds = 60;
    Future.doWhile(() async {
      if (_seconds > 0 && mounted) {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) {
          setState(() {
            _seconds--;
          });
        }
        return true;
      }
      return false;
    });
  }

  Future<void> _resendCode() async {
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);

    // Asegurar que tenemos el teléfono
    await authViewModel.initializeFromPersistedState();

    if (authViewModel.currentPhone != null) {
      final phone = authViewModel.currentPhone!.replaceFirst('+51', '');
      final success = await authViewModel.sendVerificationCode(phone);

      if (success) {
        setState(() {
          _seconds = 60;
        });
        _startTimer();

        if (mounted) {
          NotificationService.showSuccess('Código reenviado exitosamente');
        }
      } else {
        if (mounted) {
          NotificationService.showError(
            authViewModel.errorMessage ?? 'Error reenviando código',
          );
        }
      }
    } else {
      if (mounted) {
        NotificationService.showError('No se puede reenviar. Reinicia el proceso.');
      }
    }
  }

  Future<void> _verifyCode(AuthViewModel authViewModel) async {
    if (_code.length != 6) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final success = await authViewModel.verifyCode(_code);

      if (mounted) {
        if (success) {
          // Obtener el teléfono para pasar a la siguiente pantalla
          final phoneToPass =
              authViewModel.currentPhone?.replaceFirst('+51', '') ?? '';
          Navigator.pushNamed(
            context,
            '/create-password',
            arguments: phoneToPass,
          );
        } else {
          NotificationService.showError(
            authViewModel.errorMessage ?? 'Código incorrecto',
          );
        }
      }
    } catch (e) {
      print('VerifyPhone - Error verificando código: $e');
      if (mounted) {
        NotificationService.showError('Error verificando código. Intenta nuevamente.');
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
    final authViewModel = Provider.of<AuthViewModel>(context);
    final bool isCodeValid = _code.length == 6;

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
                  AppStrings.verifyPhoneTitle,
                  style: AppTextStyles.poppinsHeading2.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 100))
                .slideY(begin: -0.2, end: 0),
            const SizedBox(height: 4),
            _buildSubtitle(),
            const SizedBox(height: 32),
            VerificationCodeInput(
              length: 6,
              onChanged: (value) {
                setState(() {
                  _code = value;
                });
              },
              onCompleted: (value) {
                setState(() {
                  _code = value;
                });
              },
            ),
            const SizedBox(height: 16),
            _buildResendSection(),
            const Spacer(),
            CustomButton(
              text: AppStrings.verifyCode,
              isEnabled: isCodeValid && !_isLoading,
              isLoading: _isLoading,
              backgroundColor:
                  isCodeValid
                      ? Theme.of(context).colorScheme.secondary
                      : Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.3),
              textColor:
                  isCodeValid
                      ? Theme.of(context).colorScheme.onSecondary
                      : Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
              onPressed:
                  isCodeValid && !_isLoading
                      ? () => _verifyCode(authViewModel)
                      : null,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return Text(
      AppStrings.verifyPhoneTitle,
      style: AppTextStyles.poppinsHeading2,
    );
  }

  Widget _buildSubtitle() {
    if (_isLoading) {
      return Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(
            'Cargando número...',
            style: AppTextStyles.interBodySmall.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      );
    }

    if (_formattedPhone.isEmpty || _formattedPhone == 'Número no disponible') {
      return Text(
        'No se pudo cargar el número de teléfono',
        style: AppTextStyles.interBodySmall.copyWith(
          color: Theme.of(context).colorScheme.error,
        ),
      );
    }

    return RichText(
      text: TextSpan(
        style: AppTextStyles.interBodySmall.copyWith(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        ),
        children: [
          const TextSpan(text: 'Ingresa el código enviado a '),
          TextSpan(
            text: _formattedPhone,
            style: AppTextStyles.interLink.copyWith(
              decoration: TextDecoration.underline,
              color: Theme.of(context).colorScheme.secondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeInput() {
    return VerificationCodeInput(
      length: 6,
      onChanged: (value) {
        setState(() {
          _code = value;
        });
      },
      onCompleted: (value) {
        setState(() {
          _code = value;
        });
      },
    );
  }

  Widget _buildResendSection() {
    return _seconds > 0
        ? Text(
          'Reenviar código en ${_seconds}s',
          style: AppTextStyles.interBodySmall.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        )
        : GestureDetector(
          onTap: _resendCode,
          child: Text(
            'Reenviar código',
            style: AppTextStyles.interLink.copyWith(
              color: Theme.of(context).colorScheme.secondary,
            ),
          ),
        );
  }

  Widget _buildVerifyButton(bool isCodeValid, AuthViewModel authViewModel) {
    return CustomButton(
      text: AppStrings.verifyCode,
      isEnabled: isCodeValid,
      backgroundColor:
          isCodeValid
              ? Theme.of(context).colorScheme.secondary
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
      textColor:
          isCodeValid
              ? Theme.of(context).colorScheme.onSecondary
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      onPressed: isCodeValid ? () => _verifyCode(authViewModel) : null,
    );
  }
}
