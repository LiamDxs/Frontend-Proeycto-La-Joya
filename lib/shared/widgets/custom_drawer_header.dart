import 'package:flutter/material.dart';
import 'package:joya_express/core/constants/app_text_styles.dart';
import '../../../../domain/entities/user_entity.dart';

/// Widget que representa el encabezado del Drawer personalizado.
/// Muestra la foto de perfil, nombre y número de teléfono del usuario.
/// Si no hay usuario o foto, muestra un avatar por defecto.
class CustomDrawerHeader extends StatefulWidget {
  final UserEntity? user;

  const CustomDrawerHeader({super.key, this.user});

  @override
  State<CustomDrawerHeader> createState() => _CustomDrawerHeaderState();
}

class _CustomDrawerHeaderState extends State<CustomDrawerHeader>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _gradientAnimation;

  @override
  void initState() {
    super.initState();

    // Configurar animación de gradiente
    _animationController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _gradientAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    // Iniciar animación en loop
    _animationController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _gradientAnimation,
      builder: (context, child) {
        return Container(
          width: double.infinity,
          height: 200,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: [0.0, _gradientAnimation.value, 1.0],
              colors: [
                Theme.of(context).primaryColor,
                Theme.of(context).primaryColorDark,
                Theme.of(context).primaryColor.withValues(alpha: 0.8),
              ],
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Foto de perfil del usuario (o avatar por defecto)
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: ClipOval(
                      child:
                          widget.user?.profilePhoto != null &&
                                  widget.user!.profilePhoto!.isNotEmpty
                              ? Image.network(
                                widget.user!.profilePhoto!,
                                fit: BoxFit.cover,
                                loadingBuilder: (
                                  context,
                                  child,
                                  loadingProgress,
                                ) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) {
                                  print(
                                    '❌ [DRAWER] Error cargando imagen: $error',
                                  );
                                  return _buildDefaultAvatar();
                                },
                              )
                              : _buildDefaultAvatar(),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Nombre del usuario (o "Usuario" si no hay datos)
                  Flexible(
                    child: Text(
                      widget.user?.fullName ?? 'Usuario',
                      style: AppTextStyles.poppinsHeading3.copyWith(
                        color: Colors.white,
                        fontSize: 18, // Reducir tamaño si es necesario
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 2),

                  // Número de teléfono
                  Flexible(
                    child: Text(
                      widget.user?.phone ?? '',
                      style: AppTextStyles.interBodySmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13, // Asegurar tamaño consistente
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Widget auxiliar para mostrar un avatar por defecto si no hay foto de perfil
  Widget _buildDefaultAvatar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.person, size: 35, color: Colors.grey.shade600),
    );
  }
}
