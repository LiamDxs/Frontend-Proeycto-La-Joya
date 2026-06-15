import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import '../../core/theme/app_theme.dart';

/// Widget de loading animado con diferentes estilos
/// Utiliza flutter_spinkit y lottie para animaciones atractivas
class AnimatedLoading extends StatelessWidget {
  final LoadingType type;
  final String? message;
  final Color? color;
  final double size;
  final bool showMessage;

  const AnimatedLoading({
    super.key,
    this.type = LoadingType.threeBounce,
    this.message,
    this.color,
    this.size = 50,
    this.showMessage = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loadingColor = color ?? AppTheme.primaryRed;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLoadingWidget(loadingColor),
          if (showMessage && message != null) ...[
            const SizedBox(height: 16),
            Text(
              message!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            )
                .animate()
                .fadeIn(delay: const Duration(milliseconds: 300))
                .slideY(begin: 0.3, end: 0),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingWidget(Color loadingColor) {
    switch (type) {
      case LoadingType.threeBounce:
        return SpinKitThreeBounce(
          color: loadingColor,
          size: size,
        );
      case LoadingType.wave:
        return SpinKitWave(
          color: loadingColor,
          size: size,
        );
      case LoadingType.pulse:
        return SpinKitPulse(
          color: loadingColor,
          size: size,
        );
      case LoadingType.fadingCircle:
        return SpinKitFadingCircle(
          color: loadingColor,
          size: size,
        );
      case LoadingType.rotatingPlain:
        return SpinKitRotatingPlain(
          color: loadingColor,
          size: size,
        );
      case LoadingType.doubleBounce:
        return SpinKitDoubleBounce(
          color: loadingColor,
          size: size,
        );
      case LoadingType.wanderingCubes:
        return SpinKitWanderingCubes(
          color: loadingColor,
          size: size,
        );
      case LoadingType.custom:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(size / 2),
          ),
          child: const Icon(
            Icons.local_taxi,
            color: Colors.white,
          ),
        )
            .animate(onPlay: (controller) => controller.repeat())
            .rotate(duration: const Duration(seconds: 2));
    }
  }
}

/// Overlay de loading que cubre toda la pantalla
class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;
  final LoadingType type;
  final Color? backgroundColor;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
    this.type = LoadingType.threeBounce,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: backgroundColor ?? Colors.black.withValues(alpha: 0.5),
            child: AnimatedLoading(
              type: type,
              message: message ?? 'Cargando...',
            ),
          )
              .animate()
              .fadeIn(duration: const Duration(milliseconds: 200)),
      ],
    );
  }
}

/// Loading específico para pantallas de autenticación
class AuthLoadingWidget extends StatelessWidget {
  final String message;

  const AuthLoadingWidget({
    super.key,
    this.message = 'Verificando credenciales...',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.darkSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(40),
            ),
            child: const Icon(
              Icons.local_taxi,
              color: Colors.white,
              size: 40,
            ),
          )
              .animate(onPlay: (controller) => controller.repeat())
              .scale(
                begin: const Offset(1, 1),
                end: const Offset(1.1, 1.1),
                duration: const Duration(milliseconds: 1000),
              )
              .then()
              .scale(
                begin: const Offset(1.1, 1.1),
                end: const Offset(1, 1),
                duration: const Duration(milliseconds: 1000),
              ),
          const SizedBox(height: 16),
          Text(
            'Joya Express',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppTheme.primaryRed,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          SpinKitThreeBounce(
            color: AppTheme.primaryRed,
            size: 30,
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: const Duration(milliseconds: 300))
        .scale(
          begin: const Offset(0.8, 0.8),
          end: const Offset(1, 1),
          duration: const Duration(milliseconds: 300),
          curve: Curves.elasticOut,
        );
  }
}

/// Loading para mapas
class MapLoadingWidget extends StatelessWidget {
  const MapLoadingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.darkBackground,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(50),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryRed.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.map,
                color: Colors.white,
                size: 50,
              ),
            )
                .animate(onPlay: (controller) => controller.repeat())
                .rotate(duration: const Duration(seconds: 3)),
            const SizedBox(height: 24),
            Text(
              'Cargando mapa...',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
            ),
            const SizedBox(height: 16),
            SpinKitWave(
              color: AppTheme.primaryRed,
              size: 40,
            ),
          ],
        ),
      ),
    );
  }
}

enum LoadingType {
  threeBounce,
  wave,
  pulse,
  fadingCircle,
  rotatingPlain,
  doubleBounce,
  wanderingCubes,
  custom,
}
