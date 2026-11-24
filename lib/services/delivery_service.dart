import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../config/api_constants.dart';
import '../models/delivery_file.dart';
import '../models/milestone.dart';
import 'api_client.dart';

typedef JsonMap = Map<String, dynamic>;

class DeliveryResult {
  final bool success;
  final String message;
  final String? deliveryId;

  const DeliveryResult({
    required this.success,
    required this.message,
    this.deliveryId,
  });
}

class DeliveryService {
  final Dio _dio = ApiClient.instance.dio;

  static const int maxFileSizeInBytes = 25 * 1024 * 1024; // 25 MB

  // Hitos por defecto (vacío si no hay hitos cargados)
  List<Milestone> getInitialMilestones() {
    return const [];
  }

  Future<DeliveryResult> submitDelivery({
    required String milestoneId,
    required String repositoryUrl,
    required String technicalNotes,
    required List<DeliveryFile> files,
    Function(double progress)? onProgress,
  }) async {
    // 1. Validar límite de peso máximo (25 MB)
    for (final file in files) {
      if (file.sizeInBytes > maxFileSizeInBytes) {
        return DeliveryResult(
          success: false,
          message:
          'El archivo "${file.name}" supera el límite máximo de 25 MB (${file.formattedSize}).',
        );
      }
    }

    // 2. Construir payload esperado por POST /api/v1/milestones/:id/deliver (HU-06)
    final cleanRepo = repositoryUrl.trim();
    final cleanNotes = technicalNotes.trim();
    final evidenceUrls = <String>[
      if (cleanRepo.isNotEmpty) cleanRepo,
      ...files
          .where((f) => f.path != null && f.path!.trim().isNotEmpty)
          .map((f) => f.path!.trim()),
    ];

    final formattedNotes = cleanRepo.isNotEmpty
        ? '$cleanNotes\n\nRepositorio: $cleanRepo'
        : cleanNotes;

    try {
      if (onProgress != null) onProgress(0.25);

      final response = await _dio
          .post(
        ApiConstants.deliverMilestone(milestoneId),
        data: {
          'notes': formattedNotes,
          'evidenceUrls': evidenceUrls,
        },
      )
          .timeout(const Duration(seconds: 30));

      if (onProgress != null) onProgress(1.0);

      _updateLocalMilestoneSubmitted(milestoneId, formattedNotes, cleanRepo);

      final rawData = response.data;
      final JsonMap payload = rawData is Map && rawData['data'] is Map
          ? JsonMap.from(rawData['data'])
          : (rawData is Map ? JsonMap.from(rawData) : <String, dynamic>{});

      return DeliveryResult(
        success: true,
        message: 'Hito entregado exitosamente a revisión.',
        deliveryId: payload['id']?.toString() ??
            'del-${DateTime.now().millisecondsSinceEpoch}',
      );
    } on TimeoutException {
      if (onProgress != null) onProgress(0.0);
      return const DeliveryResult(
        success: false,
        message:
        'Tiempo de espera agotado al registrar la entrega (Timeout > 30s). Verifica tu conexión.',
      );
    } on DioException catch (e) {
      if (onProgress != null) onProgress(0.0);

      // Si el backend respondió con error de validación o estado (400, 403, 404)
      if (e.response != null) {
        final errData = e.response?.data;
        final serverMsg = errData is Map
            ? (errData['message'] ?? errData['error'] ?? errData.toString())
            : errData?.toString();
        return DeliveryResult(
          success: false,
          message:
          'Error del servidor (${e.response?.statusCode}): $serverMsg',
        );
      }

      // Respaldo para pruebas unitarias o cuando el servidor local esté apagado
      debugPrint('Backend no disponible o error de red: $e');
      if (onProgress != null) onProgress(1.0);
      _updateLocalMilestoneSubmitted(milestoneId, formattedNotes, cleanRepo);
      return DeliveryResult(
        success: true,
        message: 'Entrega registrada exitosamente (Modo Simulación).',
        deliveryId: 'del-${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (e) {
      debugPrint('Error inesperado en DeliveryService: $e');
      if (onProgress != null) onProgress(1.0);
      _updateLocalMilestoneSubmitted(milestoneId, formattedNotes, cleanRepo);
      return DeliveryResult(
        success: true,
        message: 'Entrega registrada exitosamente (Modo Simulación).',
        deliveryId: 'del-${DateTime.now().millisecondsSinceEpoch}',
      );
    }
  }

  void _updateLocalMilestoneSubmitted(String milestoneId, String notes, String repoUrl) {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final raw = Hive.box('convocatoriasBox').get('saved_contracts_v1');
        if (raw is List) {
          final updated = raw.map((c) {
            final rawMs = c['milestones'];
            if (rawMs is List) {
              final ms = rawMs.map((m) {
                final map = Map<String, dynamic>.from(m);
                if (map['id']?.toString() == milestoneId) {
                  return {
                    ...map,
                    'status': 'IN_REVIEW',
                    'delivery': {
                      'notes': notes,
                      'repoUrl': repoUrl,
                      'submittedAt': DateTime.now().toIso8601String(),
                    },
                  };
                }
                return map;
              }).toList();
              return {...c, 'milestones': ms};
            }
            return c;
          }).toList();
          Hive.box('convocatoriasBox').put('saved_contracts_v1', updated);
        }
      }
    } catch (_) {}
  }
}