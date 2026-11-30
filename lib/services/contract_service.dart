import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_constants.dart';
import '../models/contract_model.dart';
import '../models/payment_method_model.dart';
import 'auth_service.dart';

class ContractService {
  final AuthService _authService = AuthService();

  Future<Map<String, String>> _getHeaders() async {
    final token = await _authService.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Lista los contratos activos del usuario autenticado
  Future<List<ContractModel>> getContracts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse(ApiConstants.contracts),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final dynamic rawList = body['data'] ?? body['contracts'] ?? body;
        if (rawList is List) {
          return rawList.map((item) => ContractModel.fromJson(item)).toList();
        }
      }
      return _getMockContracts();
    } catch (_) {
      return _getMockContracts();
    }
  }

  /// Obtiene el detalle de un contrato específico
  Future<ContractModel?> getContractById(String contractId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse(ApiConstants.contractDetail(contractId)),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final dynamic raw = body['data'] ?? body;
        if (raw is Map<String, dynamic>) {
          return ContractModel.fromJson(raw);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fondea el contrato reteniendo fondos en custodia Escrow (HU-05)
  Future<Map<String, dynamic>> fundContractEscrow({
    required String contractId,
    required String paymentMethod,
    String? cardLast4,
    bool autoStart = true,
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse(ApiConstants.fundContract(contractId)),
        headers: headers,
        body: jsonEncode({
          'autoStart': autoStart,
          'paymentMethod': paymentMethod,
          'cardLast4': cardLast4,
        }),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          'message': body['message'] ?? 'Fondos retenidos en custodia Escrow exitosamente.',
          'data': body['data'],
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Error al procesar el fondeo en custodia.',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error de conexión con el backend de custodia: $e',
      };
    }
  }

  /// Aprueba un hito técnico y libera fondos retenidos (HU-07)
  Future<Map<String, dynamic>> approveMilestone(String milestoneId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse(ApiConstants.approveMilestone(milestoneId)),
        headers: headers,
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          'message': body['message'] ?? 'Hito aprobado y pago liberado exitosamente.',
          'data': body['data'],
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'No se pudo aprobar el hito.',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error de conexión al aprobar el entregable: $e',
      };
    }
  }

  /// Solicita correcciones técnicas sobre el entregable (HU-06)
  Future<Map<String, dynamic>> requestCorrections({
    required String milestoneId,
    required String feedback,
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse(ApiConstants.requestCorrections(milestoneId)),
        headers: headers,
        body: jsonEncode({
          'feedback': feedback,
          'comments': feedback,
        }),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          'message': body['message'] ?? 'Correcciones enviadas al especialista.',
          'data': body['data'],
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'No se pudieron registrar las correcciones.',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error de conexión: $e',
      };
    }
  }

  /// Lista las tarjetas y métodos de pago registrados (FREEL-31)
  Future<List<PaymentMethodModel>> getPaymentMethods() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse(ApiConstants.paymentMethods),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final dynamic rawList = body['data'] ?? body;
        if (rawList is List) {
          return rawList.map((m) => PaymentMethodModel.fromJson(m)).toList();
        }
      }
      return _getDefaultCards();
    } catch (_) {
      return _getDefaultCards();
    }
  }

  /// Mock para fallback fluido si el usuario no tiene backend corriendo aún
  List<PaymentMethodModel> _getDefaultCards() {
    return [
      PaymentMethodModel(
        id: 'pm-demo-1',
        cardBrand: 'visa',
        last4: '4829',
        expMonth: 12,
        expYear: 2028,
        isDefault: true,
      ),
      PaymentMethodModel(
        id: 'pm-demo-2',
        cardBrand: 'mastercard',
        last4: '7104',
        expMonth: 8,
        expYear: 2027,
        isDefault: false,
      ),
    ];
  }

  List<ContractModel> _getMockContracts() {
    return [
      ContractModel(
        id: 'eb7c2981-2049-40c2-a75d-eb054f818c68',
        projectTitle: 'Plataforma E-Commerce B2B con Pagos en Custodia',
        projectDescription:
            'Implementación de pasarelas, microservicios y liquidación programada.',
        clientName: 'Sofia Ramirez (Fintech Global)',
        freelancerName: 'Mateo Villalobos',
        freelancerRole: 'Arquitecto Full-Stack & Especialista Fintech',
        totalAmount: 4200.0,
        escrowBalance: 1200.0,
        currency: 'USD',
        status: 'IN_PROGRESS',
        milestones: [
          ContractMilestone(
            id: 'm1',
            order: 1,
            title: 'Base de datos y sistema de retención de pagos',
            description: 'Estructura principal de PostgreSQL y reglas de depósito.',
            amount: 1400.0,
            status: 'APPROVED',
          ),
          ContractMilestone(
            id: 'm2',
            order: 2,
            title: 'Módulo de inspección técnica y hash SHA-256',
            description: 'Entregable técnico subido con firma criptográfica y notas.',
            amount: 1600.0,
            status: 'IN_REVISION',
            delivery: MilestoneDelivery(
              id: 'del-02',
              deliverableHash: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
              fileName: 'auditoria_seguridad_escrow_v2.pdf',
              repoUrl: 'https://github.com/freelancerhub/escrow-vault-core',
              demoUrl: 'https://staging.freelancerhub.dev/vault-inspect',
              notes:
                  'Se implementó la verificación de firma digital, inmutabilidad de entregables y comprobante PDF conforme a HU-06.',
              submittedAt: DateTime.now().subtract(const Duration(hours: 4)),
            ),
          ),
          ContractMilestone(
            id: 'm3',
            order: 3,
            title: 'Panel de seguimiento de envíos y entrega final',
            description: 'Tablero para actualizar estado de envíos y cierre.',
            amount: 1200.0,
            status: 'TODO',
          ),
        ],
      ),
      ContractModel(
        id: 'draft-contract-cloud-k8s',
        projectTitle: 'Arquitectura Cloud Microservicios con Kubernetes y Vault',
        projectDescription:
            'Diseño de infraestructura segura con HashiCorp Vault y clúster K8s.',
        clientName: 'Sofia Ramirez',
        freelancerName: 'Mateo Villalobos',
        freelancerRole: 'DevOps & Cloud Security Architect',
        totalAmount: 3800.0,
        escrowBalance: 0.0,
        currency: 'USD',
        status: 'DRAFT',
        milestones: [
          ContractMilestone(
            id: 'k8s-m1',
            order: 1,
            title: 'Topología de red y configuración Terraform',
            description: 'Infraestructura como código para VPC y clústeres privados.',
            amount: 1800.0,
            status: 'TODO',
          ),
          ContractMilestone(
            id: 'k8s-m2',
            order: 2,
            title: 'Integración Vault y rotación automática de secretos',
            description: 'Políticas de control de accesos e inyección de secretos.',
            amount: 2000.0,
            status: 'TODO',
          ),
        ],
      ),
    ];
  }
}
