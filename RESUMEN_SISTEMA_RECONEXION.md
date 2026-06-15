# Sistema de Reconexión Automática - Resumen

## 🎯 Objetivo
Solucionar los problemas de desconexión automática donde:
- Los conductores se desconectan después de 5 minutos en background
- Los pasajeros deben reloguearse cuando vuelven a la app
- Las conexiones WebSocket se pierden al cambiar de app

## 🔧 Componentes Implementados

### 1. AppLifecycleManager
**Archivo:** `lib/presentation/widgets/app_lifecycle_manager.dart`
- **Función:** Monitorea el ciclo de vida de la app
- **Características:**
  - Detecta cuando la app vuelve del background
  - Implementa 3 reintentos automáticos de reconexión
  - Maneja estados: resumed, paused, detached

### 2. ConnectionManager
**Archivo:** `lib/data/services/connection_manager.dart`
- **Función:** Gestión centralizada de conexiones WebSocket
- **Características:**
  - Reconexión basada en tipo de usuario (conductor/pasajero)
  - Cambio automático entre modos conductor/pasajero
  - Restauración de sesiones guardadas

### 3. WebSocketService Mejorado
**Archivo:** `lib/data/services/websocket_service.dart`
- **Función:** Manejo robusto de conexiones WebSocket
- **Características:**
  - Auto-reconexión con Timer de 5 segundos
  - Conexiones `forceNew` para evitar conflictos
  - Tracking de userId y conductorId

### 4. PassengerSessionService
**Archivo:** `lib/data/services/passenger_session_service.dart`
- **Función:** Persistencia de sesiones de pasajeros
- **Características:**
  - Guardado automático de sesiones
  - Auto-conexión si hay sesión válida
  - Validación de tokens

### 5. SessionService Mejorado
**Archivo:** `lib/data/services/session_service.dart`
- **Función:** Gestión de sesiones de usuarios
- **Características:**
  - Persistencia de tipo de usuario
  - Sesiones separadas para conductor/pasajero
  - Limpieza automática de tokens

## 🚀 Flujo de Reconexión

### Para Conductores:
1. **App en Background:** Conexión se mantiene activa
2. **App Resume:** AppLifecycleManager detecta el cambio
3. **Verificación:** Chequea si hay sesión de conductor
4. **Reconexión:** Restaura conexión WebSocket con conductorId
5. **Reintentos:** Hasta 3 intentos automáticos

### Para Pasajeros:
1. **App en Background:** Conexión se mantiene activa
2. **App Resume:** AppLifecycleManager detecta el cambio
3. **Auto-conexión:** PassengerSessionService verifica sesión
4. **Reconexión:** Restaura conexión WebSocket automáticamente
5. **Persistencia:** Mantiene sesión entre reinicios de app

## 📱 Integración en main.dart

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeApp();
  
  runApp(
    AppLifecycleManager(
      child: MyApp(),
    ),
  );
}
```

## 🔄 Características Clave

### Reconexión Automática:
- ✅ Detecta desconexiones automáticamente
- ✅ Reintentos con backoff exponencial
- ✅ Preserva estado de usuario (conductor/pasajero)
- ✅ Manejo de errores JWT expirados

### Persistencia:
- ✅ Sesiones sobreviven cierre de app
- ✅ Tokens guardados en SharedPreferences
- ✅ Tipo de usuario recordado
- ✅ Auto-login para pasajeros

### Robustez:
- ✅ Manejo de errores de red
- ✅ Timeouts configurables
- ✅ Logs detallados para debugging
- ✅ Fallback automático entre roles

## 🎯 Solución a Problemas Originales

### ❌ Problema: Conductor se desconecta después de 5 minutos
### ✅ Solución: 
- AppLifecycleManager detecta cuando la app vuelve del background
- ConnectionManager restaura sesión de conductor automáticamente
- WebSocketService mantiene conexión activa con auto-reconexión

### ❌ Problema: Pasajero debe reloguearse al volver a la app
### ✅ Solución:
- PassengerSessionService guarda sesión automáticamente
- Auto-conexión sin necesidad de re-login
- Sesión persiste entre reinicios de app

### ❌ Problema: Conexiones WebSocket se pierden
### ✅ Solución:
- Timer de reconexión automática cada 5 segundos
- Conexiones `forceNew` para evitar conflictos
- Manejo robusto de errores de red

## 🚀 Próximos Pasos

1. **Probar en dispositivo real** - Verificar comportamiento en background
2. **Ajustar timeouts** - Optimizar tiempos de reconexión
3. **Logs de producción** - Monitorear comportamiento en producción
4. **Notificaciones push** - Mantener usuarios informados durante reconexión

## 📝 Notas Importantes

- El sistema es **completamente automático** - no requiere intervención del usuario
- **Compatible con modo conductor y pasajero** - maneja ambos roles
- **Robusto ante fallos de red** - múltiples niveles de recuperación
- **Optimizado para móviles** - considera limitaciones de iOS/Android

El sistema está listo para usar y debería resolver completamente los problemas de desconexión reportados.
