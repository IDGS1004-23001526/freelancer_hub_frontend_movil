import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/contract_model.dart';
import '../../services/contract_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/delivery_inspection_modal.dart';
import 'contract_funding_screen.dart';

class ContractTrackingScreen extends StatefulWidget {
  const ContractTrackingScreen({super.key});

  @override
  State<ContractTrackingScreen> createState() => _ContractTrackingScreenState();
}

class _ContractTrackingScreenState extends State<ContractTrackingScreen> {
  final ContractService _contractService = ContractService();

  List<ContractModel> _contracts = [];
  ContractModel? _selectedContract;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadContracts();
  }

  Future<void> _loadContracts() async {
    setState(() => _isLoading = true);
    final list = await _contractService.getContracts();
    if (mounted) {
      setState(() {
        _contracts = list;
        if (list.isNotEmpty) {
          _selectedContract = list.first;
        }
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    final contract = _selectedContract;
    final milestones = contract?.milestones ?? [];

    final todoList = milestones.where((m) => m.status == 'TODO' || m.status == 'IN_PROGRESS').toList();
    final inRevisionList = milestones.where((m) => m.status == 'IN_REVISION').toList();
    final approvedList = milestones.where((m) => m.status == 'APPROVED').toList();

    final approvedAmount = approvedList.fold<double>(0.0, (acc, m) => acc + m.amount);
    final escrowAmount = inRevisionList.fold<double>(0.0, (acc, m) => acc + m.amount) +
        todoList.fold<double>(0.0, (acc, m) => acc + m.amount);

    final totalCount = milestones.length;
    final progressPct = totalCount > 0 ? (approvedList.length / totalCount) : 0.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Contratos & Custodia Escrow',
          style: GoogleFonts.poppins(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadContracts,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Selector de Contrato
                if (_contracts.isNotEmpty) ...[
                  Text(
                    'Contrato en seguimiento:',
                    style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedContract?.id,
                        items: _contracts.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(
                              '${c.projectTitle} — ${c.freelancerName}',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          );
                        }).toList(),
                        onChanged: (newId) {
                          if (newId != null) {
                            setState(() {
                              _selectedContract = _contracts.firstWhere((c) => c.id == newId);
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (contract == null) ...[
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Text(
                        'No hay contratos activos para mostrar.',
                        style: GoogleFonts.poppins(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ] else ...[
                  // Tarjeta Encabezado del Contrato
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: contract.status == 'IN_PROGRESS' || contract.status == 'FUNDED'
                                    ? const Color(0xFFE8F5E9)
                                    : AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                contract.status == 'IN_PROGRESS' ? 'EN EJECUCIÓN' : contract.status,
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: contract.status == 'IN_PROGRESS'
                                      ? AppColors.accentGreen
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                            Text(
                              '#${contract.id.substring(0, 8)}',
                              style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          contract.projectTitle,
                          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Especialista: ${contract.freelancerName} (${contract.freelancerRole})',
                          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const Divider(height: 24),

                        // Métricas Financieras
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF8E1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('EN CUSTODIA', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.orange.shade800)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '\$${escrowAmount.toStringAsFixed(0)} USD',
                                      style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                    ),
                                    Text('Protegido', style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('LIBERADO', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.accentGreen)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '\$${approvedAmount.toStringAsFixed(0)} USD',
                                      style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                    ),
                                    Text('${approvedList.length} de $totalCount pagados', style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Barra de Progreso
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Avance del Contrato:', style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
                            Text('${(progressPct * 100).toInt()}%', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progressPct,
                            minHeight: 8,
                            backgroundColor: AppColors.border,
                            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accentGreen),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Botón para Ir a Pantalla de Fondeo de Contrato (HU-05)
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ContractFundingScreen(initialContract: contract),
                          ),
                        ).then((_) => _loadContracts());
                      },
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        side: const BorderSide(color: AppColors.primary),
                      ),
                      icon: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
                      label: Text(
                        'Gestionar Fondeo de Custodia Escrow',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.primary, fontSize: 13),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Columnas / Secciones de Hitos
                  _buildSectionTitle('Por Hacer / En Preparación', todoList.length, Colors.blueGrey),
                  ...todoList.map((m) => _buildMilestoneCard(contract, m)),

                  const SizedBox(height: 16),
                  _buildSectionTitle('En Revisión (Requiere tu Inspección)', inRevisionList.length, Colors.orange),
                  if (inRevisionList.isEmpty)
                    _buildEmptyState('No hay entregas pendientes de revisión por ahora.')
                  else
                    ...inRevisionList.map((m) => _buildMilestoneCard(contract, m, isHighlighted: true)),

                  const SizedBox(height: 16),
                  _buildSectionTitle('Aprobados & Pagados', approvedList.length, AppColors.accentGreen),
                  if (approvedList.isEmpty)
                    _buildEmptyState('Ningún hito ha sido aprobado aún.')
                  else
                    ...approvedList.map((m) => _buildMilestoneCard(contract, m)),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
        ),
      ),
    );
  }

  Widget _buildMilestoneCard(ContractModel contract, ContractMilestone milestone, {bool isHighlighted = false}) {
    final isApproved = milestone.status == 'APPROVED';
    final isInRevision = milestone.status == 'IN_REVISION';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isHighlighted
              ? Colors.orange
              : (isApproved ? AppColors.accentGreen.withValues(alpha: 0.4) : AppColors.border),
          width: isHighlighted ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isApproved
                      ? const Color(0xFFE8F5E9)
                      : (isInRevision ? const Color(0xFFFFF3E0) : AppColors.background),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Hito #${milestone.order}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isApproved
                        ? AppColors.accentGreen
                        : (isInRevision ? Colors.orange.shade800 : AppColors.primary),
                  ),
                ),
              ),
              Text(
                '\$${milestone.amount.toStringAsFixed(0)} USD',
                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            milestone.title,
            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          if (milestone.description != null) ...[
            const SizedBox(height: 4),
            Text(
              milestone.description!,
              style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 12),

          // Botón para Abrir Modal de Inspección de Entrega Técnica (HU-06)
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton.icon(
              onPressed: () {
                DeliveryInspectionModal.show(
                  context: context,
                  contract: contract,
                  milestone: milestone,
                  onApproved: () => _loadContracts(),
                  onCorrectionsRequested: () => _loadContracts(),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isInRevision ? Colors.orange : (isApproved ? AppColors.primary : AppColors.background),
                foregroundColor: isInRevision || isApproved ? Colors.white : AppColors.textPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: isInRevision || isApproved ? Colors.transparent : AppColors.border,
                  ),
                ),
              ),
              icon: Icon(
                isInRevision ? Icons.visibility : (isApproved ? Icons.verified : Icons.fact_check_outlined),
                size: 16,
              ),
              label: Text(
                isInRevision
                    ? 'Inspeccionar Entrega Técnica'
                    : (isApproved ? 'Ver Evidencia Aprobada' : 'Ver Detalles de Hito'),
                style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
