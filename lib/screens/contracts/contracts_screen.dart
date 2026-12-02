import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../services/milestone_service.dart';
import '../../services/profile_service.dart' hide JsonMap;
import '../../theme/app_colors.dart';
import '../deliveries/submit_delivery_screen.dart';
import '../../widgets/contracts_kanban_view.dart';
import 'approve_milestone_screen.dart';

class ContractsScreen extends StatefulWidget {
  const ContractsScreen({super.key});

  @override
  State<ContractsScreen> createState() => _ContractsScreenState();
}

class _ContractsScreenState extends State<ContractsScreen> {
  final MilestoneService _milestoneService = MilestoneService();
  final ProfileService _profileService = ProfileService();

  bool _isLoading = true;
  bool _isFunding = false;
  bool _isKanbanMode = false;
  String _userRole = 'FREELANCER';
  List<JsonMap> _contracts = [];

  @override
  void initState() {
    super.initState();
    _initScreenData();
  }

  Future<void> _initScreenData() async {
    setState(() => _isLoading = true);

    // 1. Obtener rol del usuario autenticado (CLIENT o FREELANCER)
    try {
      AuthBloc? authBloc;
      try {
        authBloc = BlocProvider.of<AuthBloc>(context, listen: false);
      } catch (_) {
        authBloc = null;
      }

      final blocRole = authBloc?.state.user?.role;
      if (blocRole != null && blocRole.isNotEmpty) {
        _userRole = blocRole.toUpperCase();
      } else {
        final profile = await _profileService.fetchProfile();
        if (profile != null && profile.role.isNotEmpty) {
          _userRole = profile.role.toUpperCase();
        }
      }
    } catch (e) {
      debugPrint('ContractsScreen: usando rol por defecto ($_userRole): $e');
    }

    // 2. Cargar contratos reales desde GET /api/v1/contracts
    try {
      final remoteContracts = await _milestoneService.getMyContracts();
      _contracts = remoteContracts;
    } catch (e) {
      debugPrint('ContractsScreen: error al cargar contratos: $e');
      _contracts = [];
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleFundContract(String contractId) async {
    setState(() => _isFunding = true);
    try {
      await _milestoneService.fundContract(contractId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contrato fondeado exitosamente en custodia Escrow (HU-05).',
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _initScreenData();
    } catch (e) {
      if (!mounted) return;
      final cleanMsg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(cleanMsg),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _isFunding = false);
    }
  }

  void _showBlindReviewDialog(String contractId, String counterpartName) {
    int rating = 5;
    final commentCtrl = TextEditingController(
      text: 'Excelente entrega. El sistema cumple perfectamente con todos los requerimientos acordados.',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final existingReview = _milestoneService.getStoredReview(contractId);
            final isSubmitted = existingReview != null;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified, color: Colors.green, size: 24),
                          const SizedBox(width: 8),
                          Text(
                            'Evaluación Ciega Mutua',
                            style: GoogleFonts.poppins(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Las calificaciones se revelan simultáneamente una vez enviadas, protegiendo la retroalimentación justa (HU-08).',
                    style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  if (isSubmitted) ...[
                    // Evaluaciones reveladas
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tu Calificación Enviada:',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.green.shade900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: List.generate(
                              5,
                              (i) => Icon(
                                i < ((existingReview['rating'] as num?)?.toInt() ?? 5)
                                    ? Icons.star
                                    : Icons.star_border,
                                color: Colors.amber,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '"${existingReview['comment']}"',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Retroalimentación de $counterpartName:',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: List.generate(
                              5,
                              (i) => const Icon(Icons.star, color: Colors.amber, size: 18),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '"${existingReview['counterpartComment'] ?? 'Excelente comunicación y pagos liberados puntualmente contra entrega verificada.'}"',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Formulario de calificación
                    Text(
                      'Calificación para $counterpartName:',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(5, (index) {
                        final starVal = index + 1;
                        return IconButton(
                          onPressed: () => setModalState(() => rating = starVal),
                          icon: Icon(
                            starVal <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: Colors.amber,
                            size: 32,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: commentCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Comentarios sobre el trabajo entregado',
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await _milestoneService.submitBlindReview(
                            contractId: contractId,
                            rating: rating,
                            comment: commentCtrl.text.trim(),
                          );
                          setModalState(() {});
                          setState(() {});
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('¡Evaluación ciega registrada y revelada con éxito!'),
                              backgroundColor: Colors.green,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          'Enviar Calificación Ciega',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isClient = _userRole == 'CLIENT';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Contratos y Entregables',
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            Text(
              isClient
                  ? 'Vista Contratante · Fondeo y Aprobación Biométrica'
                  : 'Vista Freelancer · Entrega de Evidencias',
              style: GoogleFonts.poppins(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isKanbanMode ? Icons.view_agenda_outlined : Icons.view_kanban_outlined,
              color: AppColors.primary,
            ),
            tooltip: _isKanbanMode ? 'Ver Lista de Contratos' : 'Ver Tablero Kanban',
            onPressed: () {
              setState(() => _isKanbanMode = !_isKanbanMode);
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            tooltip: 'Actualizar contratos',
            onPressed: _initScreenData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : Column(
              children: [
                // Selector de modo de vista (Lista de Contratos vs Tablero Kanban)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: Colors.white,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isKanbanMode = false),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: !_isKanbanMode ? AppColors.primary : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.article_outlined,
                                  size: 16,
                                  color: !_isKanbanMode ? Colors.white : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Contratos (Lista)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: !_isKanbanMode ? Colors.white : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isKanbanMode = true),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            decoration: BoxDecoration(
                              color: _isKanbanMode ? AppColors.primary : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.view_kanban_outlined,
                                  size: 16,
                                  color: _isKanbanMode ? Colors.white : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Tablero Kanban',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _isKanbanMode ? Colors.white : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Vista activa
                Expanded(
                  child: _isKanbanMode
                      ? ContractsKanbanView(
                          contracts: _contracts,
                          isClient: isClient,
                          onRefresh: _initScreenData,
                          onFundContract: _handleFundContract,
                          onApproveMilestone: (mId, cId) async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ApproveMilestoneScreen(
                                  milestoneId: mId,
                                  contractId: cId,
                                ),
                              ),
                            );
                            _initScreenData();
                          },
                          onSubmitDelivery: (cId) async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SubmitDeliveryScreen(
                                  contractId: cId,
                                ),
                              ),
                            );
                            _initScreenData();
                          },
                          onBlindReview: (cId, name) {
                            _showBlindReviewDialog(cId, name);
                          },
                        )
                      : RefreshIndicator(
                          onRefresh: _initScreenData,
                          color: AppColors.primary,
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text(
                                'Contratos Activos',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_contracts.isEmpty)
                                _buildEmptyContractsView(isClient)
                              else
                                ..._contracts.map((c) => _buildContractCard(c, isClient)),
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyContractsView(bool isClient) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.assignment_outlined,
              color: AppColors.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Sin contratos activos',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isClient
                ? 'Aún no has formalizado ningún contrato. Revisa las postulaciones recibidas en tu convocatoria y acéptala para formalizar el contrato y fondear el fideicomiso Escrow.'
                : 'Aún no tienes contratos asignados. Postúlate a convocatorias disponibles para comenzar a trabajar con pagos protegidos.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContractCard(JsonMap contract, bool isClient) {
    final String contractId = contract['id']?.toString() ?? '';
    final String code = contract['code']?.toString() ??
        (contractId.length > 12
            ? 'CT-${contractId.substring(0, 8).toUpperCase()}'
            : contractId);

    final dynamic rawProject = contract['project'];
    final String title = rawProject is Map
        ? (rawProject['title']?.toString() ?? 'Proyecto Activo')
        : (contract['title']?.toString() ?? 'Proyecto Activo');

    final dynamic rawFreelancer = contract['freelancer'];
    final dynamic rawClient = contract['client'];
    final String counterpart = isClient
        ? 'Freelancer: ${rawFreelancer is Map ? (rawFreelancer['name'] ?? 'Profesional Asignado') : 'Profesional Asignado'}'
        : 'Cliente: ${rawClient is Map ? (rawClient['name'] ?? 'Contratante') : 'Contratante'}';

    final dynamic rawMilestones = contract['milestones'];
    final List<JsonMap> milestones = rawMilestones is List
        ? rawMilestones
        .whereType()
        .map((m) => JsonMap.from(m))
        .toList()
        : [];

    // Priorizar el primer hito en revisión; si no hay ninguno, el primer hito aún no completado
    final JsonMap activeMilestone = milestones.firstWhere(
      (m) {
        final st = (m['status'] ?? '').toString().toUpperCase();
        return st == 'IN_REVIEW' ||
            st == 'REVISION_DE_EVIDENCIAS' ||
            st == 'DELIVERED' ||
            st == 'EN_REVISION';
      },
      orElse: () => milestones.firstWhere(
        (m) {
          final st = (m['status'] ?? '').toString().toUpperCase();
          return st != 'APPROVED' && st != 'COMPLETED' && st != 'COMPLETADO';
        },
        orElse: () => milestones.isNotEmpty
            ? milestones.first
            : <String, dynamic>{'id': 'milestone-01', 'status': 'FUNDED'},
      ),
    );

    final String rawStatus =
        (contract['status'] ?? 'IN_EXECUTION').toString().toUpperCase();
    final double escrowBalance =
        (contract['escrowBalance'] as num?)?.toDouble() ?? 0.0;
    final bool isContractFunded = rawStatus == 'FUNDED' ||
        rawStatus == 'IN_PROGRESS' ||
        rawStatus == 'COMPLETED' ||
        escrowBalance > 0;

    final bool allApproved = milestones.isNotEmpty &&
        milestones.every((m) {
          final s = (m['status'] ?? '').toString().toUpperCase();
          return s == 'APPROVED' || s == 'COMPLETED' || s == 'COMPLETADO';
        });

    final bool isCompleted = rawStatus == 'COMPLETED' || allApproved;

    final String activeMilestoneId =
        activeMilestone['id']?.toString() ?? 'milestone-01';
    final bool hasUnfundedMilestones = !isContractFunded &&
        (rawStatus == 'DRAFT' ||
            milestones.any((m) {
              final st = (m['status'] ?? '').toString().toUpperCase();
              return st == 'UNFUNDED' ||
                  st == 'PENDING' ||
                  st == 'PENDIENTE_DE_PAGO';
            }));

    String statusBadgeText = 'En Ejecución';
    Color statusBadgeBg = Colors.blue.shade50;
    Color statusBadgeFg = Colors.blue.shade800;

    if (isCompleted) {
      statusBadgeText = 'Convocatoria Finalizada';
      statusBadgeBg = Colors.green.shade50;
      statusBadgeFg = Colors.green.shade800;
    } else if (!isContractFunded && (rawStatus == 'DRAFT' || hasUnfundedMilestones)) {
      statusBadgeText = 'Pendiente de Fondeo';
      statusBadgeBg = Colors.orange.shade50;
      statusBadgeFg = Colors.orange.shade800;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Encabezado Código + Estado
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    code,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBadgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusBadgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusBadgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            counterpart,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),

          // Lista de hitos sin overflow horizontal
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: List.generate(milestones.length, (idx) {
                final m = milestones[idx];
                final int order = (m['order'] as num?)?.toInt() ?? (idx + 1);
                final String mTitle =
                    m['title']?.toString() ?? 'Hito $order';
                final double amount =
                    (m['amount'] as num?)?.toDouble() ?? 0.0;
                final String status =
                    (m['status'] ?? 'UNFUNDED').toString().toUpperCase();
                final bool isFunded = isContractFunded ||
                    status == 'FUNDED' ||
                    status == 'IN_PROGRESS' ||
                    status == 'IN_REVIEW' ||
                    status == 'COMPLETED' ||
                    status == 'COMPLETADO';

                String statusLabel = 'Estado: Sin fondeo en custodia';
                Color statusColor = AppColors.textSecondary;
                if (status == 'COMPLETED' || status == 'COMPLETADO') {
                  statusLabel = 'Estado: Completado y Liberado';
                  statusColor = Colors.green.shade800;
                } else if (status == 'IN_REVIEW' ||
                    status == 'REVISION_DE_EVIDENCIAS') {
                  statusLabel = 'Estado: Entregado · En revisión';
                  statusColor = Colors.blue.shade800;
                } else if (isFunded) {
                  statusLabel = 'Estado: Fondeado en Escrow (Listo)';
                  statusColor = Colors.green.shade700;
                }

                return Column(
                  children: [
                    if (idx > 0) const Divider(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isFunded
                              ? Icons.check_circle
                              : Icons.lock_outline_rounded,
                          size: 18,
                          color: isFunded
                              ? Colors.green.shade600
                              : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'H$order: $mTitle',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '\$${amount.toStringAsFixed(0)} USD',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isFunded
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                statusLabel,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 16),

          // ACCIONES EXCLUSIVAS SEGÚN EL ESTADO Y ROL DEL USUARIO
          if (isCompleted) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.celebration_rounded, color: Colors.green, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '¡Todos los hitos fueron aprobados y pagados con éxito! La convocatoria ha concluido.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  final String counterpartName = isClient
                      ? (rawFreelancer is Map
                          ? (rawFreelancer['name'] ?? 'Freelancer')
                          : 'Freelancer')
                      : (rawClient is Map
                          ? (rawClient['name'] ?? 'Cliente')
                          : 'Cliente');
                  _showBlindReviewDialog(contractId, counterpartName);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.star_rate_rounded, size: 22),
                label: Text(
                  'Evaluación Ciega Mutua (HU-08)',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ] else if (!isClient) ...[
            // ROL FREELANCER: Únicamente entrega de evidencias (HU-06)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubmitDeliveryScreen(
                        contractId: contractId,
                      ),
                    ),
                  );
                  _initScreenData();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.upload_file_rounded, size: 19),
                label: Text(
                  'Entregar Hito (HU-06)',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          ] else ...[
            // ROL CLIENT (CONTRATANTE): Aprobación biométrica (HU-07) y Fondeo (HU-05)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ApproveMilestoneScreen(
                        milestoneId: activeMilestoneId,
                        contractId: contractId,
                      ),
                    ),
                  );
                  _initScreenData();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.fingerprint_rounded, size: 22),
                label: Text(
                  'Revisar y Aprobar con Biometría (HU-07)',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            if (hasUnfundedMilestones) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed:
                  _isFunding ? null : () => _handleFundContract(contractId),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.account_balance_rounded, size: 18),
                  label: Text(
                    _isFunding
                        ? 'Fondeando en Escrow...'
                        : 'Fondear Contrato en Escrow (HU-05)',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}