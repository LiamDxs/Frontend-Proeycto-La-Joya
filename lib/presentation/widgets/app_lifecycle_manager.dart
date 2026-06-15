import 'package:flutter/material.dart';
import 'package:joya_express/data/services/connection_manager.dart';

class AppLifecycleManager extends StatefulWidget {
  final Widget child;
  const AppLifecycleManager({super.key, required this.child});

  @override
  State<AppLifecycleManager> createState() => _AppLifecycleManagerState();
}

class _AppLifecycleManagerState extends State<AppLifecycleManager>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    print('🔄 [AppLifecycle] Observador de ciclo de vida iniciado');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    print('🔄 [AppLifecycle] Observador de ciclo de vida terminado');
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    print('🔄 [AppLifecycle] Estado cambió a: $state');

    switch (state) {
      case AppLifecycleState.resumed:
        print(
          '🔄 [AppLifecycle] App ha vuelto al primer plano. Verificando conexión...',
        );
        // Dar un pequeño delay para que la app se estabilice
        Future.delayed(const Duration(milliseconds: 1000), () {
          _reconnectBasedOnUserType();
        });
        break;
      case AppLifecycleState.paused:
        print(
          '⏸️ [AppLifecycle] App en segundo plano. Manteniendo conexión...',
        );
        // NO hacer nada - mantener conexión activa
        break;
      case AppLifecycleState.inactive:
        print('⏸️ [AppLifecycle] App inactiva temporalmente');
        // NO hacer nada - estado temporal
        break;
      case AppLifecycleState.detached:
        print('💔 [AppLifecycle] App desconectada completamente');
        // Solo aquí podríamos considerar desconectar
        break;
      case AppLifecycleState.hidden:
        print('🫥 [AppLifecycle] App oculta');
        // NO hacer nada - mantener conexión
        break;
    }
  }

  /// Reconectar basado en el tipo de usuario con retry automático
  Future<void> _reconnectBasedOnUserType() async {
    try {
      print('🔄 [AppLifecycle] Iniciando proceso de reconexión...');

      // Intentar reconectar hasta 3 veces
      for (int i = 0; i < 3; i++) {
        try {
          await ConnectionManager.instance.connectBasedOnUserType();
          print('✅ [AppLifecycle] Reconexión exitosa en intento ${i + 1}');
          return;
        } catch (e) {
          print('❌ [AppLifecycle] Intento ${i + 1} falló: $e');
          if (i < 2) {
            print('🔄 [AppLifecycle] Reintentando en 2 segundos...');
            await Future.delayed(const Duration(seconds: 2));
          }
        }
      }

      print('❌ [AppLifecycle] Reconexión falló después de 3 intentos');
    } catch (e) {
      print('❌ [AppLifecycle] Error en reconexión: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
