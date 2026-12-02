import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricAuthOutcome {
  authenticated,
  canceled,
  fallbackPinRequired,
}

class BiometricService {
  static final BiometricService _instance = BiometricService._internal();
  factory BiometricService() => _instance;
  BiometricService._internal();

  final LocalAuthentication _auth = LocalAuthentication();

  Future<bool> isBiometricsAvailable() async {
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isDeviceSupported = await _auth.isDeviceSupported();
      return canCheck || isDeviceSupported;
    } catch (e) {
      debugPrint('Error comprobando biometría: $e');
      return false;
    }
  }

  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (e) {
      debugPrint('Error obteniendo tipos de biometría: $e');
      return [];
    }
  }

  /// Autentica al usuario distinguiendo entre éxito, cancelación voluntaria
  /// o hardware/PIN de sistema no configurado (en cuyo caso la UI puede pedir PIN in-app).
  Future<BiometricAuthOutcome> authenticateDetailed({
    required String reason,
  }) async {
    try {
      final bool isSupported = await isBiometricsAvailable();

      if (!isSupported) {
        debugPrint('Biometría o PIN de dispositivo no configurado en este entorno.');
        return BiometricAuthOutcome.fallbackPinRequired;
      }

      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // Permite PIN o patrón del sistema
          useErrorDialogs: true,
        ),
      );

      if (didAuthenticate) {
        await HapticFeedback.heavyImpact();
        return BiometricAuthOutcome.authenticated;
      }

      return BiometricAuthOutcome.canceled;
    } on PlatformException catch (e) {
      debugPrint('PlatformException en autenticación: ${e.code} - ${e.message}');
      final code = e.code.toLowerCase();
      // Si el dispositivo no tiene biometría/PIN configurado o el plugin no puede abrir el prompt nativo,
      // ofrecer PIN de seguridad in-app en lugar de bloquear al usuario.
      if (code.contains('notavailable') ||
          code.contains('notenrolled') ||
          code.contains('passcodenotset') ||
          code.contains('no_fragment_activity') ||
          code.contains('otheroperatingsystem')) {
        return BiometricAuthOutcome.fallbackPinRequired;
      }
      return BiometricAuthOutcome.canceled;
    } catch (e) {
      debugPrint('Error inesperado en autenticación biométrica: $e');
      return BiometricAuthOutcome.fallbackPinRequired;
    }
  }

  /// Autentica al usuario usando Huella Dactilar, FaceID o PIN del sistema.
  /// Si el usuario cancela o falla, retorna false sin realizar ninguna acción.
  Future<bool> authenticate({
    required String reason,
  }) async {
    final outcome = await authenticateDetailed(reason: reason);
    return outcome == BiometricAuthOutcome.authenticated;
  }
}
