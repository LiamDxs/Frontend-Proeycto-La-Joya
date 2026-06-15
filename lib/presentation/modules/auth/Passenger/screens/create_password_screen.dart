import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/presentation/modules/auth/Passenger/viewmodels/auth_viewmodel.dart';
import 'package:provider/provider.dart';
import '../widgets/password_strength_indicator.dart';

class CreatePasswordScreen extends StatefulWidget {
  const CreatePasswordScreen({super.key});
  @override
  State<CreatePasswordScreen> createState() => _CreatePasswordScreenState();
}

class _CreatePasswordScreenState extends State<CreatePasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  String _password = '';

  // Validaciones usando las mismas reglas que el widget PasswordTextField
  bool get hasMinLength => _password.length >= 8;
  bool get hasNumber => _password.contains(RegExp(r'[0-9]'));
  bool get hasUppercase => _password.contains(RegExp(r'[A-Z]'));
  bool get hasLowercase => _password.contains(RegExp(r'[a-z]'));

  bool get isPasswordValid =>
      hasMinLength && hasNumber && hasUppercase && hasLowercase;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _goToAccountSetup(AuthViewModel authViewModel) {
    authViewModel.saveTempPassword(_passwordController.text);
    Navigator.pushNamed(context, '/account-setup');
  }

  @override
  Widget build(BuildContext context) {
    // Obtiene el ViewModel de autenticación usando Provider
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
            // Título usando constantes de strings y estilos
            Text(
                  AppStrings.createPasswordTitle,
                  style: AppTextStyles.poppinsHeading2.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 100))
                .slideY(begin: -0.2, end: 0),
            const SizedBox(height: 4),
            // Subtítulo usando constantes
            Text(
                  AppStrings.createPasswordSubtitle,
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
            // Campo de contraseña personalizado que incluye validación y indicadores
            PasswordTextField(
                  controller: _passwordController,
                  hintText: 'Password01',
                  onChanged: (value) {
                    setState(() {
                      _password = value;
                    });
                  },
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 300))
                .slideX(begin: -0.2, end: 0),
            const SizedBox(height: 32),
            // Botón usando las constantes de colores y estilos
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isPasswordValid
                          ? Theme.of(context).colorScheme.secondary
                          : Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                onPressed:
                    isPasswordValid
                        ? () => _goToAccountSetup(authViewModel)
                        : null,
                child: Text(
                  AppStrings.createPasswordButton,
                  style:
                      isPasswordValid
                          ? AppTextStyles.poppinsButton.copyWith(
                            color: Theme.of(context).colorScheme.onSecondary,
                          )
                          : AppTextStyles.poppinsButtonDisabled,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
