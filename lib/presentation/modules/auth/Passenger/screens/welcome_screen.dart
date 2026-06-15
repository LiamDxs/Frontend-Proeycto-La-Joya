import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:joya_express/core/constants/app_strings.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import 'package:joya_express/core/theme/app_theme.dart';
import 'package:joya_express/shared/widgets/index.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  void dispose() {
    // Limpiar notificaciones activas al salir de la pantalla
    NotificationService.cancelAllToasts();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      // Usar el color de fondo del tema oscuro
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  screenHeight -
                  MediaQuery.of(context).padding.top -
                  MediaQuery.of(context).padding.bottom,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      // Espaciado superior adaptativo
                      SizedBox(height: screenHeight * 0.09),

                      // Contenedor estilizado para la imagen del mototaxi
                      _buildMototaxiImageContainer(screenWidth),

                      // Espaciado entre imagen y título
                      SizedBox(height: screenHeight * 0.03),

                      // Título de la aplicación optimizado
                      _buildAppTitle(),
                    ],
                  ),

                  // Sección de botones
                  _buildButtonSection(context, screenHeight),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMototaxiImageContainer(double screenWidth) {
    return Container(
          width: screenWidth * 0.7,
          height: screenWidth * 0.7,
          constraints: const BoxConstraints(
            maxWidth: 280,
            maxHeight: 280,
            minWidth: 200,
            minHeight: 200,
          ),
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryRed.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _buildMototaxiImage(),
          ),
        )
        .animate()
        .fadeIn(duration: const Duration(milliseconds: 800))
        .scale(
          begin: const Offset(0.8, 0.8),
          end: const Offset(1, 1),
          duration: const Duration(milliseconds: 800),
          curve: Curves.elasticOut,
        )
        .then()
        .shimmer(
          duration: const Duration(milliseconds: 1500),
          color: AppTheme.accentGold.withValues(alpha: 0.3),
        );
  }

  //Mostramos la imagen aunque este cargando
  Widget _buildMototaxiImage() {
    return FutureBuilder<void>(
      future: _precacheImage(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildErrorState();
        } else {
          return _buildImageWidget();
        }
      },
    );
  }

  Future<void> _precacheImage() async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  Widget _buildErrorState() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).primaryColor.withValues(alpha: 0.1),
            Theme.of(context).primaryColor.withValues(alpha: 0.05),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.directions_car_rounded,
              size: 80,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 12),
            const Text('🚗', style: TextStyle(fontSize: 32)),
          ],
        ),
      ),
    );
  }

  Widget _buildImageWidget() {
    return Image.asset(
      'assets/images/mototaxi.png',
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        debugPrint('Error cargando imagen: $error');
        return _buildErrorState();
      },
    );
  }

  Widget _buildAppTitle() {
    return Hero(
      tag: 'app_title',
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Primera parte del título con gradiente
            ShaderMask(
                  shaderCallback:
                      (bounds) => AppTheme.primaryGradient.createShader(bounds),
                  child: Text(
                    AppStrings.appName_1,
                    style: AppTextStyles.poppinsHeading1.copyWith(
                      fontSize: 49,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 400))
                .slideX(
                  begin: -0.3,
                  end: 0,
                  duration: const Duration(milliseconds: 600),
                ),

            // Segunda parte del título con efecto dorado
            ShaderMask(
                  shaderCallback:
                      (bounds) => AppTheme.goldGradient.createShader(bounds),
                  child: Text(
                    AppStrings.appName_2,
                    style: AppTextStyles.poppinsHeading1.copyWith(
                      fontSize: 49,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 600))
                .slideX(
                  begin: 0.3,
                  end: 0,
                  duration: const Duration(milliseconds: 600),
                )
                .then()
                .shimmer(
                  duration: const Duration(milliseconds: 2000),
                  color: AppTheme.accentGold.withValues(alpha: 0.5),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildButtonSection(BuildContext context, double screenHeight) {
    return Padding(
      padding: EdgeInsets.only(bottom: screenHeight * 0.09),
      child: Column(
        children: [
          // Botón Registrarse con animación elegante
          AnimatedButton(
                text: AppStrings.register,
                icon: Icons.person_add_outlined,
                onPressed: () {
                  Navigator.pushNamed(context, '/phone-input');
                },
                useGradient: true,
                gradientColors: [
                  Theme.of(context).primaryColor,
                  Theme.of(context).primaryColorDark,
                ],
              )
              .animate()
              .fadeIn(delay: const Duration(milliseconds: 300))
              .slideY(
                begin: 0.3,
                end: 0,
                duration: const Duration(milliseconds: 600),
              ),

          const SizedBox(height: 16),

          // Botón Iniciar Sesión con estilo outline
          AnimatedOutlineButton(
                text: AppStrings.login,
                icon: Icons.login_outlined,
                borderColor: Theme.of(context).primaryColor,
                textColor: Theme.of(context).primaryColor,
                onPressed: () {
                  Navigator.pushNamed(context, '/login');
                },
              )
              .animate()
              .fadeIn(delay: const Duration(milliseconds: 500))
              .slideY(
                begin: 0.3,
                end: 0,
                duration: const Duration(milliseconds: 600),
              ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

}
