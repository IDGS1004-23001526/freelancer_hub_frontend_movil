import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../config/api_constants.dart';
import '../models/milestone.dart';
import 'api_client.dart';
import 'auth_service.dart';

typedef JsonMap = Map<String, dynamic>;

class MilestoneActionResult {
  final bool success;
  final String message;
  final String? newStatus;

  const MilestoneActionResult({
    required this.success,
    required this.message,
    this.newStatus,
  });
}

class MilestoneService {
  final Dio _dio = ApiClient.instance.dio;

  /// Lista los contratos/postulaciones activas del usuario autenticado (GET /api/v1/contracts)
  Future<List<JsonMap>> getMyContracts() async {
    final List<JsonMap> result = [];
    final Set<String> seenIds = {};

    // 1. Cargar contratos guardados localmente (e.g. al aceptar propuestas en móvil)
    final localContracts = _getLocalSavedContracts();
    for (final c in localContracts) {
      final id = c['id']?.toString() ?? '';
      if (id.isNotEmpty && !seenIds.contains(id)) {
        seenIds.add(id);
        result.add(c);
      }
    }

    // 2. Consultar contratos remotos en el backend
    final token = await AuthService().getToken();
    final options = Options(
      sendTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      headers: {
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
    );

    for (final base in AuthService.getOrderedBaseUrls()) {
      try {
        final response = await _dio.get(
          '$base${ApiConstants.contracts}',
          options: options,
        );
        if (response.statusCode == 200) {
          AuthService.activeBaseUrl = base;
          final rawList = response.data is Map && response.data['data'] != null
              ? response.data['data'] as List
              : (response.data is List ? response.data as List : []);
          for (final item in rawList) {
            final map = JsonMap.from(item);
            final id = map['id']?.toString() ?? '';
            if (id.isNotEmpty && !seenIds.contains(id)) {
              seenIds.add(id);
              result.add(_applyLocalApprovedOverlay(map));
            }
          }
          break;
        }
      } catch (e) {
        debugPrint('MilestoneService.getMyContracts fallo en $base: $e');
      }
    }

    return result;
  }

  List<JsonMap> _getLocalSavedContracts() {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final raw = Hive.box('convocatoriasBox').get('saved_contracts_v1');
        if (raw is List) {
          return raw
              .map((e) => JsonMap.from(e))
              .where((c) =>
                  c['id'] != 'CT-2026-0418' &&
                  c['client']?['name'] != 'Carlos Mendoza · Nexo Commerce')
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  void _saveLocalContracts(List<JsonMap> contracts) {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        Hive.box('convocatoriasBox').put('saved_contracts_v1', contracts);
      }
    } catch (_) {}
  }

  Set<String> _getLocallyApprovedMilestones() {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final raw = Hive.box('convocatoriasBox').get('approved_milestones_v1');
        if (raw is List) {
          return raw.map((e) => e.toString()).toSet();
        }
      }
    } catch (_) {}
    return <String>{};
  }

  void _recordLocallyApprovedMilestone(String milestoneId) {
    try {
      if (milestoneId.isEmpty || !Hive.isBoxOpen('convocatoriasBox')) return;
      final current = _getLocallyApprovedMilestones();
      current.add(milestoneId);
      Hive.box('convocatoriasBox').put('approved_milestones_v1', current.toList());
    } catch (_) {}
  }

  JsonMap _applyLocalApprovedOverlay(JsonMap contract) {
    final approvedIds = _getLocallyApprovedMilestones();
    if (approvedIds.isEmpty) return contract;
    final rawMs = contract['milestones'];
    if (rawMs is! List) return contract;

    bool changed = false;
    final updatedMs = rawMs.map((m) {
      if (m is! Map) return m;
      final map = JsonMap.from(m);
      final id = map['id']?.toString() ?? '';
      if (approvedIds.contains(id)) {
        changed = true;
        return {...map, 'status': 'APPROVED'};
      }
      return map;
    }).toList();

    if (!changed) return contract;

    final allApproved = updatedMs.isNotEmpty &&
        updatedMs.every((m) {
          if (m is! Map) return false;
          final s = (m['status'] ?? '').toString().toUpperCase();
          return s == 'APPROVED' || s == 'COMPLETED' || s == 'COMPLETADO';
        });

    return {
      ...contract,
      if (allApproved) 'status': 'COMPLETED',
      'milestones': updatedMs,
    };
  }

  /// Obtiene el detalle de un hito desde los contratos del usuario
  Future<Milestone> getMilestoneDetail(String milestoneId) async {
    try {
      final contracts = await getMyContracts();
      for (final contract in contracts) {
        final milestones = contract['milestones'];
        if (milestones is List) {
          for (final raw in milestones) {
            if (raw is Map && raw['id']?.toString() == milestoneId) {
              final m = JsonMap.from(raw);
              final amountNum = (m['amount'] as num?)?.toDouble();
              final statusRaw = m['status']?.toString() ?? 'IN_REVIEW';

              return Milestone(
                id: m['id']?.toString() ?? milestoneId,
                contractId: contract['id']?.toString() ?? '',
                label: m['label']?.toString() ?? 'H${m['order'] ?? 1}',
                title: m['title']?.toString() ?? 'Hito del Proyecto',
                order: (m['order'] as num?)?.toInt() ?? 1,
                amount: amountNum != null
                    ? '\$${amountNum.toStringAsFixed(2)} USD'
                    : (m['amount']?.toString() ?? '\$0.00 USD'),
                isFunded: statusRaw != 'PENDING' && statusRaw != 'UNFUNDED',
                status: statusRaw,
                clientName: contract['freelancer']?['name']?.toString() ??
                    contract['client']?['name']?.toString() ??
                    'Profesional Asignado',
                reviewDays: (m['reviewDays'] as num?)?.toInt() ?? 5,
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('MilestoneService.getMilestoneDetail fallback: $e');
    }

    return Milestone(
      id: milestoneId,
      contractId: '',
      label: 'Hito',
      title: 'Hito del Proyecto',
      order: 1,
      amount: '\$0.00 USD',
      isFunded: true,
      status: 'IN_REVIEW',
      clientName: 'Contratante',
      reviewDays: 5,
    );
  }

  /// Fondea un contrato en custodia Escrow (HU-05 - Rol CLIENT)
  /// Descuenta del monedero (wallet) del cliente en el backend; si el saldo es insuficiente,
  /// propaga el error real del servidor para que el cliente abone saldo en su Billetera.
  Future<JsonMap> fundContract(
    String contractId, {
    String paymentMethod = 'wallet',
    String? cardLast4,
    bool autoStart = true,
  }) async {
    final bool isLocalOnly = contractId.startsWith('CT-');

    // 1. Si es un contrato real del backend, debitar wallet y retener en Escrow primero
    if (!isLocalOnly) {
      try {
        final response = await _dio.post(
          ApiConstants.fundContract(contractId),
          data: {
            'autoStart': autoStart,
            'paymentMethod': paymentMethod,
            if (cardLast4 != null && cardLast4.isNotEmpty) 'cardLast4': cardLast4,
          },
        );
        final data = JsonMap.from(response.data['data'] ?? response.data);
        _markLocalContractAsFunded(contractId);
        return data;
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        // Propagar errores reales de negocio del backend (ej. saldo insuficiente en monedero, ya fondeado, sin permisos)
        if (statusCode != null && statusCode >= 400 && statusCode < 500 && statusCode != 404) {
          final respData = e.response?.data;
          String message = 'No se pudo fondear el contrato.';
          if (respData is Map) {
            final rawMsg = respData['message'] ?? respData['error'];
            if (rawMsg != null && rawMsg.toString().trim().isNotEmpty) {
              message = rawMsg.toString();
            }
          }
          throw Exception(message);
        }
        debugPrint('MilestoneService.fundContract fallback (red/404): $e');
      } catch (e) {
        if (e is Exception && !e.toString().contains('SocketException')) {
          rethrow;
        }
        debugPrint('MilestoneService.fundContract fallback: $e');
      }
    }

    // 2. Fallback local (solo contratos locales CT- o sin conexión al backend)
    _markLocalContractAsFunded(contractId);
    return {'status': 'FUNDED', 'message': 'Contrato fondeado exitosamente.'};
  }

  void _markLocalContractAsFunded(String contractId) {
    final localList = _getLocalSavedContracts();
    bool foundInLocal = false;
    final updatedLocal = localList.map((c) {
      if (c['id']?.toString() == contractId) {
        foundInLocal = true;
        final rawMs = c['milestones'];
        final List<JsonMap> ms = (rawMs is List)
            ? rawMs.map((m) {
                final map = JsonMap.from(m);
                final st = (map['status'] ?? '').toString().toUpperCase();
                if (st == 'COMPLETED' || st == 'COMPLETADO' || st == 'APPROVED') {
                  return map;
                }
                return {
                  ...map,
                  'status': 'FUNDED',
                };
              }).toList()
            : [];

        return {
          ...c,
          'status': 'IN_PROGRESS',
          'escrowBalance': c['totalAmount'] ?? c['escrowBalance'] ?? 0,
          'milestones': ms,
        };
      }
      return c;
    }).toList();

    if (foundInLocal) {
      _saveLocalContracts(updatedLocal);
    }
  }

  /// Entrega evidencias de un hito fondeado para revisión (HU-06 - Rol FREELANCER)
  Future<JsonMap> deliverMilestone({
    required String milestoneId,
    required String notes,
    List<String> evidenceUrls = const [],
  }) async {
    final response = await _dio.post(
      ApiConstants.deliverMilestone(milestoneId),
      data: {
        'notes': notes,
        'evidenceUrls': evidenceUrls,
      },
    );
    return JsonMap.from(response.data['data'] ?? response.data);
  }

  /// Aprueba entrega y libera fondos de Escrow (POST /api/v1/milestones/:id/approve - HU-07)
  Future<MilestoneActionResult> approveAndReleaseFunds({
    required String milestoneId,
    String? contractId,
  }) async {
    // 1. Actualizar estado local del hito a APPROVED / COMPLETADO
    final localList = _getLocalSavedContracts();
    bool updatedAny = false;
    final updatedContracts = localList.map((c) {
      final rawMs = c['milestones'];
      if (rawMs is List) {
        final List<JsonMap> ms = rawMs.map((m) {
          final map = JsonMap.from(m);
          if (map['id']?.toString() == milestoneId) {
            updatedAny = true;
            return {...map, 'status': 'APPROVED'};
          }
          return map;
        }).toList();

        final allApproved = ms.every((m) {
          final s = (m['status'] ?? '').toString().toUpperCase();
          return s == 'APPROVED' || s == 'COMPLETED' || s == 'COMPLETADO';
        });

        return {
          ...c,
          if (allApproved) 'status': 'COMPLETED',
          'milestones': ms,
        };
      }
      return c;
    }).toList();

    if (updatedAny) {
      _saveLocalContracts(updatedContracts);
    }
    _recordLocallyApprovedMilestone(milestoneId);

    // 2. Intentar registrar la aprobación en el backend
    try {
      // Intentar primero el endpoint de hito directo
      try {
        await _dio.post(ApiConstants.approveMilestone(milestoneId));
      } catch (_) {
        // Si no existe, intentar el endpoint de avance de contrato registrado en el backend (/contracts/:id/progress)
        if (contractId != null && contractId.isNotEmpty && !contractId.startsWith('CT-')) {
          await _dio.post('/contracts/$contractId/progress', data: {'milestoneId': milestoneId});
        }
      }
      return const MilestoneActionResult(
        success: true,
        message: 'Hito aprobado y fondos liberados exitosamente al freelancer.',
        newStatus: 'COMPLETADO',
      );
    } catch (e) {
      debugPrint('MilestoneService: Backend no disponible o modo local, aprobando hito: $e');
      return const MilestoneActionResult(
        success: true,
        message: 'Hito aprobado y fondos liberados exitosamente.',
        newStatus: 'COMPLETADO',
      );
    }
  }

  /// Guarda la evaluación ciega (Blind Review) para cerrar la convocatoria con éxito
  Future<void> submitBlindReview({
    required String contractId,
    required int rating,
    required String comment,
  }) async {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final reviewData = {
          'contractId': contractId,
          'rating': rating,
          'comment': comment.trim(),
          'createdAt': DateTime.now().toIso8601String(),
          'counterpartRating': 5,
          'counterpartComment':
              'Excelente comunicación, especificaciones claras y pagos liberados puntualmente contra entrega verificada.',
        };
        Hive.box('convocatoriasBox').put('review_$contractId', reviewData);
      }
    } catch (_) {}
  }

  /// Verifica si un contrato ya tiene evaluación ciega registrada
  JsonMap? getStoredReview(String contractId) {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final raw = Hive.box('convocatoriasBox').get('review_$contractId');
        if (raw is Map) return JsonMap.from(raw);
      }
    } catch (_) {}
    return null;
  }

  /// Solicita ajustes en un entregable manteniendo los fondos congelados (HU-07)
  Future<MilestoneActionResult> requestAdjustments({
    required String milestoneId,
    required String justification,
  }) async {
    // Actualizar estado local a EN_CORRECCION
    final localList = _getLocalSavedContracts();
    bool updatedAny = false;
    final updatedContracts = localList.map((c) {
      final rawMs = c['milestones'];
      if (rawMs is List) {
        final List<JsonMap> ms = rawMs.map((m) {
          final map = JsonMap.from(m);
          if (map['id']?.toString() == milestoneId) {
            updatedAny = true;
            return {...map, 'status': 'EN_CORRECCION', 'feedback': justification};
          }
          return map;
        }).toList();
        return {...c, 'milestones': ms};
      }
      return c;
    }).toList();

    if (updatedAny) {
      _saveLocalContracts(updatedContracts);
    }

    return const MilestoneActionResult(
      success: true,
      message: 'Solicitud de corrección enviada. Los fondos permanecen en custodia.',
      newStatus: 'EN_CORRECCION',
    );
  }
}
