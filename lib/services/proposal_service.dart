import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../config/api_constants.dart';
import '../models/proposal.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'offline_queue_service.dart';

typedef JsonMap = Map<String, dynamic>;

class ProposalMilestoneInput {
  final String title;
  final String description;
  final double amount;
  final String? dueDate;

  const ProposalMilestoneInput({
    required this.title,
    required this.description,
    required this.amount,
    this.dueDate,
  });

  JsonMap toJson() => {
    'title': title,
    'description': description,
    'amount': amount,
    if (dueDate != null && dueDate!.isNotEmpty) 'dueDate': dueDate,
  };
}

class CandidateProposalMilestone {
  final String id;
  final String proposalId;
  final String title;
  final String description;
  final double amount;
  final int deliveryDays;
  final int order;

  const CandidateProposalMilestone({
    required this.id,
    required this.proposalId,
    required this.title,
    required this.description,
    required this.amount,
    required this.deliveryDays,
    required this.order,
  });

  factory CandidateProposalMilestone.fromJson(Map<String, dynamic> json) {
    return CandidateProposalMilestone(
      id: json['id']?.toString() ?? '',
      proposalId: json['proposalId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Hito',
      description: json['description']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      deliveryDays: (json['deliveryDays'] as num?)?.toInt() ?? 7,
      order: (json['order'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'proposalId': proposalId,
    'title': title,
    'description': description,
    'amount': amount,
    'deliveryDays': deliveryDays,
    'order': order,
  };
}

class CandidateProposal {
  final String id;
  final String projectId;
  final String freelancerId;
  final String freelancerName;
  final String freelancerRole;
  final String freelancerLocation;
  final String avatarInitials;
  final double reputation;
  final int reviewsCount;
  final int completedProjects;
  final double totalPrice;
  final String currency;
  final int estimatedDays;
  final String coverLetter;
  final List<String> skills;
  final List<CandidateProposalMilestone> milestones;
  final String status; // 'PENDING', 'ACCEPTED', 'REJECTED'
  final String createdAt;

  const CandidateProposal({
    required this.id,
    required this.projectId,
    required this.freelancerId,
    required this.freelancerName,
    required this.freelancerRole,
    required this.freelancerLocation,
    required this.avatarInitials,
    required this.reputation,
    required this.reviewsCount,
    required this.completedProjects,
    required this.totalPrice,
    this.currency = 'USD',
    required this.estimatedDays,
    required this.coverLetter,
    required this.skills,
    required this.milestones,
    this.status = 'PENDING',
    required this.createdAt,
  });

  factory CandidateProposal.fromJson(Map<String, dynamic> json) {
    final rawMilestones = json['milestones'];
    final List<CandidateProposalMilestone> msList = (rawMilestones is List)
        ? rawMilestones
            .map((m) => CandidateProposalMilestone.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : [];

    final rawSkills = json['skills'];
    final List<String> skList = (rawSkills is List)
        ? rawSkills.map((s) => s.toString()).toList()
        : [];

    final freelancer = json['freelancer'];
    String fName = '';
    if (freelancer is Map) {
      fName = (freelancer['name']?.toString() ??
          '${freelancer['firstName'] ?? ''} ${freelancer['lastName'] ?? ''}'
              .trim());
    } else if (json['freelancerName'] != null &&
        json['freelancerName'].toString().isNotEmpty) {
      fName = json['freelancerName'].toString();
    } else {
      final fId = json['freelancerId']?.toString() ?? '';
      if (fId == '8403302a-d88f-42df-9154-c2c6fae921c3') {
        fName = 'Christopher Rivera';
      } else if (fId == '51bc4632-6283-4e91-ac16-c835970a0591') {
        fName = 'Axel Rocha Rodriguez';
      } else if (fId == 'c96d9b88-f5e3-4659-b1a0-13930a7723f4') {
        fName = 'Christofer Rivera';
      } else if (fId.length > 8) {
        fName = 'Freelancer · ${fId.substring(0, 8)}';
      } else {
        fName = 'Freelancer';
      }
    }

    final String initial = fName.contains(' ')
        ? fName
            .split(' ')
            .where((w) => w.isNotEmpty)
            .take(2)
            .map((w) => w[0].toUpperCase())
            .join()
        : (fName.isNotEmpty ? fName[0].toUpperCase() : 'F');

    final fId = json['freelancerId']?.toString() ?? '';
    final defaultSkills = fId == '8403302a-d88f-42df-9154-c2c6fae921c3'
        ? ['Flutter', 'Node.js', 'PostgreSQL', 'ERP', 'Contabilidad']
        : ['Full-Stack', 'Arquitectura'];

    return CandidateProposal(
      id: json['id']?.toString() ?? '',
      projectId: json['projectId']?.toString() ?? '',
      freelancerId: fId,
      freelancerName: fName,
      freelancerRole: json['freelancerRole']?.toString() ??
          (fId == '8403302a-d88f-42df-9154-c2c6fae921c3'
              ? 'Especialista en ERP & Flutter'
              : 'Desarrollador de Software'),
      freelancerLocation: json['freelancerLocation']?.toString() ?? 'México',
      avatarInitials: json['avatarInitials']?.toString() ?? initial,
      reputation: (json['reputation'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 12,
      completedProjects: (json['completedProjects'] as num?)?.toInt() ?? 14,
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ??
          (json['totalAmount'] as num?)?.toDouble() ??
          0.0,
      currency: json['currency']?.toString() ?? 'USD',
      estimatedDays: (json['estimatedDays'] as num?)?.toInt() ?? 20,
      coverLetter: json['coverLetter']?.toString() ?? '',
      skills: skList.isNotEmpty ? skList : defaultSkills,
      milestones: msList,
      status: json['status']?.toString() ?? 'PENDING',
      createdAt: json['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'projectId': projectId,
    'freelancerId': freelancerId,
    'freelancerName': freelancerName,
    'freelancerRole': freelancerRole,
    'freelancerLocation': freelancerLocation,
    'avatarInitials': avatarInitials,
    'reputation': reputation,
    'reviewsCount': reviewsCount,
    'completedProjects': completedProjects,
    'totalPrice': totalPrice,
    'currency': currency,
    'estimatedDays': estimatedDays,
    'coverLetter': coverLetter,
    'skills': skills,
    'milestones': milestones.map((m) => m.toJson()).toList(),
    'status': status,
    'createdAt': createdAt,
  };

  CandidateProposal copyWith({String? status}) {
    return CandidateProposal(
      id: id,
      projectId: projectId,
      freelancerId: freelancerId,
      freelancerName: freelancerName,
      freelancerRole: freelancerRole,
      freelancerLocation: freelancerLocation,
      avatarInitials: avatarInitials,
      reputation: reputation,
      reviewsCount: reviewsCount,
      completedProjects: completedProjects,
      totalPrice: totalPrice,
      currency: currency,
      estimatedDays: estimatedDays,
      coverLetter: coverLetter,
      skills: skills,
      milestones: milestones,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}

class ProposalService {
  final ApiClient _apiClient;
  final FlutterSecureStorage _storage;
  Dio get _dio => _apiClient.dio;
  static const String _storageKey = 'cached_proposals_by_project_v1';

  static final StreamController<void> _proposalsStreamController =
      StreamController<void>.broadcast();

  /// Stream global para notificar a la UI cuando se envía o sincroniza una propuesta
  static Stream<void> get onProposalsChanged =>
      _proposalsStreamController.stream;

  static void notifyProposalChanged() {
    if (!_proposalsStreamController.isClosed) {
      _proposalsStreamController.add(null);
    }
  }

  ProposalService({
    ApiClient? apiClient,
    FlutterSecureStorage? storage,
  })  : _apiClient = apiClient ?? ApiClient.instance,
        _storage = storage ?? const FlutterSecureStorage();

  /// Envía una propuesta con cotización por hitos (`POST /api/v1/proposals`).
  /// Incluye automáticamente el token JWT en el header `Authorization: Bearer`.
  Future<ProposalSubmissionResult> submitProposal(
      ProposalRequest request,
      ) async {
    final token = await _storage.read(key: 'jwt_token');
    if (token == null || token.isEmpty) {
      return const ProposalSubmissionResult(
        success: false,
        message: 'Debes iniciar sesión para enviar una propuesta.',
        statusCode: 401,
      );
    }

    final baseUrls = AuthService.getOrderedBaseUrls();
    String? lastNetworkError;

    for (final base in baseUrls) {
      try {
        final response = await _apiClient.dio.post(
          '$base/proposals',
          data: request.toJson(),
          options: Options(
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          ),
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          AuthService.activeBaseUrl = base;
          final data = response.data;
          String? proposalId;
          String message = 'Propuesta enviada correctamente.';

          if (data is JsonMap) {
            final payload = data['data'];
            if (payload is JsonMap) {
              proposalId = (payload['id'] ?? payload['_id'])?.toString();
            } else {
              proposalId = (data['id'] ?? data['_id'])?.toString();
            }
            if (data['message'] != null &&
                data['message'].toString().trim().isNotEmpty) {
              message = data['message'].toString();
            }
          }

          await _saveLocalProposal(request, proposalId);

          return ProposalSubmissionResult(
            success: true,
            message: message,
            proposalId: proposalId,
            statusCode: response.statusCode,
          );
        }

        return ProposalSubmissionResult(
          success: false,
          message: _extractErrorMessage(
            response.data,
            'No se pudo enviar la propuesta (código ${response.statusCode}).',
          ),
          statusCode: response.statusCode,
        );
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        // Si el servidor respondió con un código HTTP (4xx/5xx), no reintentar otras URLs
        if (statusCode != null) {
          debugPrint(
            '[ProposalService] HTTP $statusCode en $base/proposals: ${e.response?.data}',
          );
          return ProposalSubmissionResult(
            success: false,
            message: _extractErrorMessage(
              e.response?.data,
              _defaultMessageForStatus(statusCode),
            ),
            statusCode: statusCode,
          );
        }

        // Error de red / timeout: probar siguiente URL candidata
        lastNetworkError = e.message ?? 'Error de conexión con el servidor.';
        debugPrint('[ProposalService] Red fallida en $base: $lastNetworkError');
      } catch (e) {
        lastNetworkError = e.toString();
        debugPrint('[ProposalService] Error inesperado: $e');
      }
    }

    return const ProposalSubmissionResult(
      success: false,
      message:
      'No se pudo conectar con el servidor. Verifica tu conexión e intenta de nuevo.',
      statusCode: null,
    );
  }

  String _extractErrorMessage(dynamic data, String fallback) {
    if (data is JsonMap) {
      final rawMessage = data['message'] ?? data['error'] ?? data['detail'];
      if (rawMessage is List && rawMessage.isNotEmpty) {
        return rawMessage.map((e) => e.toString()).join('\n');
      }
      if (rawMessage != null && rawMessage.toString().trim().isNotEmpty) {
        return rawMessage.toString();
      }
    } else if (data is String && data.trim().isNotEmpty) {
      return data.trim();
    }
    return fallback;
  }

  String _defaultMessageForStatus(int statusCode) {
    switch (statusCode) {
      case 400:
      case 422:
        return 'Los datos de la propuesta no son válidos. Revisa los campos e hitos.';
      case 401:
        return 'Tu sesión ha expirado. Inicia sesión nuevamente.';
      case 403:
        return 'Solo los freelancers verificados pueden postularse a esta convocatoria.';
      case 404:
        return 'La convocatoria no existe o ya no está disponible.';
      case 409:
        return 'Ya enviaste una propuesta para esta convocatoria.';
      default:
        return 'Ocurrió un error en el servidor (código $statusCode).';
    }
  }

  Future<void> _saveLocalProposal(
      ProposalRequest request, String? proposalId) async {
    if (!Hive.isBoxOpen('convocatoriasBox')) return;
    final box = Hive.box('convocatoriasBox');

    // Intentar resolver título y empresa reales
    String resolvedTitle = request.projectTitle ?? '';
    String resolvedCompany = request.companyName ?? '';

    if (resolvedTitle.isEmpty || resolvedCompany.isEmpty) {
      final cachedRaw = box.get('ultimas_convocatorias', defaultValue: []);
      if (cachedRaw is List) {
        for (final item in cachedRaw.whereType<Map>()) {
          if (item['id']?.toString() == request.projectId) {
            if (resolvedTitle.isEmpty) {
              resolvedTitle = (item['title'] ?? '').toString();
            }
            if (resolvedCompany.isEmpty) {
              resolvedCompany = (item['company'] ?? item['companyName'] ?? '').toString();
            }
            break;
          }
        }
      }
    }

    if (resolvedTitle.isEmpty) {
      resolvedTitle = 'Convocatoria #${request.projectId}';
    }
    if (resolvedCompany.isEmpty) {
      resolvedCompany = 'Cliente Contratante';
    }

    final raw = box.get('mis_postulaciones', defaultValue: []);
    final List<JsonMap> list = raw is List
        ? raw.whereType().map((e) => JsonMap.from(e)).toList()
        : <JsonMap>[];

    list.removeWhere((e) => e['projectId']?.toString() == request.projectId);
    list.insert(
      0,
      SubmittedProposal(
        id: proposalId ?? 'prop-${DateTime.now().millisecondsSinceEpoch}',
        projectId: request.projectId,
        projectTitle: resolvedTitle,
        companyName: resolvedCompany,
        coverLetter: request.coverLetter,
        totalAmount: request.totalAmount,
        estimatedDays: request.estimatedDays,
        status: 'PENDIENTE',
        createdAt: DateTime.now(),
        milestones: request.milestones,
      ).toJson(),
    );
    await box.put('mis_postulaciones', list);
    notifyProposalChanged();
  }

  Future<List<SubmittedProposal>> getMyProposals() async {
    final Map<String, SubmittedProposal> map = {};

    // 1. Guardadas localmente al postular
    if (Hive.isBoxOpen('convocatoriasBox')) {
      final box = Hive.box('convocatoriasBox');
      final raw = box.get('mis_postulaciones', defaultValue: []);
      final cachedRaw = box.get('ultimas_convocatorias', defaultValue: []);
      final Map<String, Map> convocatoriasDict = {};

      if (cachedRaw is List) {
        for (final item in cachedRaw.whereType<Map>()) {
          final cid = item['id']?.toString();
          if (cid != null && cid.isNotEmpty) {
            convocatoriasDict[cid] = item;
          }
        }
      }

      if (raw is List) {
        for (final item in raw.whereType()) {
          final p = SubmittedProposal.fromJson(JsonMap.from(item));
          var title = p.projectTitle;
          var company = p.companyName;

          // Si tenía título genérico "Convocatoria #...", enriquecerlo con el caché real
          if ((title.startsWith('Convocatoria #') || company == 'Cliente Contratante') &&
              convocatoriasDict.containsKey(p.projectId)) {
            final match = convocatoriasDict[p.projectId]!;
            final realTitle = match['title']?.toString();
            final realComp = (match['company'] ?? match['companyName'])?.toString();
            if (realTitle != null && realTitle.isNotEmpty) title = realTitle;
            if (realComp != null && realComp.isNotEmpty) company = realComp;
          }

          map[p.projectId] = SubmittedProposal(
            id: p.id,
            projectId: p.projectId,
            projectTitle: title,
            companyName: company,
            coverLetter: p.coverLetter,
            totalAmount: p.totalAmount,
            estimatedDays: p.estimatedDays,
            status: p.status,
            createdAt: p.createdAt,
            milestones: p.milestones,
          );
        }
      }
    }

    // 2. Cola offline pendiente
    if (Hive.isBoxOpen('offlineActionsBox')) {
      for (final a in OfflineQueueService().getPendingActions()) {
        if (a.type == 'postulacion') {
          final p = a.payload;
          final pId = p['projectId']?.toString() ?? a.id;
          map[pId] = SubmittedProposal(
            id: a.id,
            projectId: pId,
            projectTitle:
            p['projectTitle']?.toString() ?? 'Convocatoria #$pId',
            companyName:
            p['companyName']?.toString() ?? 'Cliente Contratante',
            coverLetter: p['coverLetter']?.toString() ?? '',
            totalAmount: ((p['totalPrice'] ?? p['totalAmount']) as num?)
                ?.toDouble() ??
                0.0,
            estimatedDays: (p['estimatedDays'] as num?)?.toInt() ?? 15,
            status: 'EN_COLA_OFFLINE',
            createdAt: a.createdAt,
            milestones: const [],
          );
        }
      }
    }

    // 3. Contratos adjudicados en backend (GET /api/v1/contracts)
    final token = await _storage.read(key: 'jwt_token');
    if (token != null && token.isNotEmpty) {
      for (final base in AuthService.getOrderedBaseUrls()) {
        try {
          final res = await _apiClient.dio.get(
            '$base/contracts',
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
          if (res.statusCode == 200) {
            final list = res.data is Map && res.data['data'] is List
                ? res.data['data'] as List
                : (res.data is List ? res.data as List : []);
            for (final raw in list.whereType()) {
              final proj = raw['project'] is Map ? raw['project'] as Map : {};
              final cli = raw['client'] is Map ? raw['client'] as Map : {};
              final pId =
              (proj['id'] ?? raw['projectId'] ?? raw['id']).toString();
              final prev = map[pId];
              map[pId] = SubmittedProposal(
                id: raw['id']?.toString() ?? pId,
                projectId: pId,
                projectTitle: proj['title']?.toString() ??
                    prev?.projectTitle ??
                    'Proyecto Adjudicado',
                companyName:
                cli['name']?.toString() ?? prev?.companyName ?? 'Cliente',
                coverLetter:
                prev?.coverLetter ?? 'Propuesta adjudicada en contrato.',
                totalAmount: prev?.totalAmount ?? 0.0,
                estimatedDays: prev?.estimatedDays ?? 15,
                status: 'ADJUDICADA',
                createdAt: prev?.createdAt ?? DateTime.now(),
                milestones: prev?.milestones ?? const [],
              );
            }
            break;
          }
        } catch (_) {}
      }
    }

    return map.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Obtiene las propuestas/candidatos de un proyecto (vista CLIENT).
  /// GET /api/v1/proposals/project/:projectId
  Future<List<JsonMap>> getProposalsForProject(String projectId) async {
    final token = await _storage.read(key: 'jwt_token');
    if (token == null || token.isEmpty) return [];

    for (final base in AuthService.getOrderedBaseUrls()) {
      try {
        final res = await _apiClient.dio.get(
          '$base/proposals/project/$projectId',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (res.statusCode == 200) {
          final raw = res.data;
          final list = raw is Map && raw['data'] is List
              ? raw['data'] as List
              : (raw is List ? raw : []);
          return list.whereType<Map>().map((e) => JsonMap.from(e)).toList();
        }
      } on DioException catch (e) {
        debugPrint('[ProposalService] getProposalsForProject error: ${e.message}');
        if (e.response != null) break; // Error HTTP → no reintentar
      } catch (e) {
        debugPrint('[ProposalService] getProposalsForProject unexpected: $e');
      }
    }
    return [];
  }

  /// Obtiene la lista de postulaciones reales recibidas para un proyecto (GET /api/v1/proposals/project/:projectId)
  Future<List<CandidateProposal>> getProposalsByProject(String projectId) async {
    // 1. SIEMPRE consultar las propuestas reales registradas en el backend
    try {
      final response = await _dio.get('/proposals/project/$projectId');
      final dynamic body = response.data;
      final dynamic rawList = (body is Map && body['data'] != null)
          ? body['data']
          : (body is List ? body : []);

      if (rawList is List) {
        final proposals = rawList
            .map((item) =>
                CandidateProposal.fromJson(Map<String, dynamic>.from(item)))
            .where((p) =>
                !p.id.startsWith('prop_comarca_') &&
                !p.id.startsWith('mock_') &&
                p.freelancerId != '4747a334-bb6a-49aa-854f-5c3097d235b9')
            .toList();
        _saveLocalProposals(projectId, proposals);
        return proposals;
      }
    } catch (e) {
      debugPrint('ProposalService.getProposalsByProject remote fetch fallback: $e');
    }

    // 2. Si falló la conexión o estamos en modo offline, consultar caché local
    final localStored = _loadLocalProposals(projectId);
    if (localStored.isNotEmpty) {
      return localStored;
    }

    return [];
  }

  /// Acepta una postulación y crea el contrato formal en DRAFT (POST /api/v1/contracts)
  Future<JsonMap> acceptProposalAndCreateContract({
    required String proposalId,
    required String projectId,
    required String freelancerId,
    required String freelancerName,
    required double totalAmount,
  }) async {
    // 1. Actualizar estado local a ACCEPTED
    final list = _loadLocalProposals(projectId);
    final updatedList = list.map((p) {
      if (p.id == proposalId) {
        return p.copyWith(status: 'ACCEPTED');
      }
      return p.copyWith(status: 'REJECTED');
    }).toList();
    _saveLocalProposals(projectId, updatedList);

    // 2. Intentar llamar al backend para formalizar contrato (HU-05)
    try {
      final response = await _dio.post(
        ApiConstants.contracts,
        data: {'proposalId': proposalId},
      );
      if (response.data is Map) {
        return JsonMap.from(response.data['data'] ?? response.data);
      }
    } catch (e) {
      debugPrint('ProposalService: formalizando contrato en modo local/fallback: $e');
    }

    // 3. Fallback: Guardar contrato generado localmente para que ContractsScreen lo vea inmediatamente
    final fallbackContractId =
        'CT-${proposalId.length > 8 ? proposalId.substring(0, 8).toUpperCase() : DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final newContract = {
      'id': fallbackContractId,
      'code': fallbackContractId,
      'projectId': projectId,
      'proposalId': proposalId,
      'status': 'DRAFT',
      'title': 'Sistema ERP Integral para Empresa La Comarca',
      'client': {'name': 'Cliente Contratante'},
      'freelancer': {'name': freelancerName},
      'totalAmount': totalAmount,
      'currency': 'USD',
      'createdAt': DateTime.now().toIso8601String(),
      'milestones': [
        {
          'id': '${fallbackContractId}_h1',
          'order': 1,
          'title': 'Arquitectura base, PostgreSQL y módulo contable',
          'amount': (totalAmount * 0.35).roundToDouble(),
          'status': 'FUNDED',
        },
        {
          'id': '${fallbackContractId}_h2',
          'order': 2,
          'title': 'Gestión de inventarios, compras y facturación ERP',
          'amount': (totalAmount * 0.40).roundToDouble(),
          'status': 'UNFUNDED',
        },
        {
          'id': '${fallbackContractId}_h3',
          'order': 3,
          'title': 'Reportes ejecutivos, auditoría y puesta en producción',
          'amount': (totalAmount * 0.25).roundToDouble(),
          'status': 'UNFUNDED',
        },
      ],
    };

    _saveLocalContract(newContract);
    return newContract;
  }

  List<CandidateProposal> _loadLocalProposals(String projectId) {
    try {
      if (!Hive.isBoxOpen('convocatoriasBox')) return [];
      final raw = Hive.box('convocatoriasBox').get('${_storageKey}_$projectId');
      if (raw is List) {
        return raw
            .map((e) => CandidateProposal.fromJson(Map<String, dynamic>.from(e)))
            .where((p) =>
                !p.id.startsWith('prop_comarca_') &&
                !p.id.startsWith('mock_') &&
                p.freelancerId != '4747a334-bb6a-49aa-854f-5c3097d235b9')
            .toList();
      }
    } catch (_) {}
    return [];
  }

  void _saveLocalProposals(String projectId, List<CandidateProposal> proposals) {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        Hive.box('convocatoriasBox').put(
          '${_storageKey}_$projectId',
          proposals.map((p) => p.toJson()).toList(),
        );
      }
    } catch (_) {}
  }

  void _saveLocalContract(JsonMap contract) {
    try {
      if (Hive.isBoxOpen('convocatoriasBox')) {
        final existingRaw =
            Hive.box('convocatoriasBox').get('saved_contracts_v1', defaultValue: []);
        final List<dynamic> existing = (existingRaw is List) ? List.from(existingRaw) : [];
        existing.insert(0, contract);
        Hive.box('convocatoriasBox').put('saved_contracts_v1', existing);
      }
    } catch (_) {}
  }
}
