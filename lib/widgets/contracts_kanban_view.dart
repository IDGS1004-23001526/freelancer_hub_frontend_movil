import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

class KanbanItem {
  final String contractId;
  final String contractCode;
  final String projectTitle;
  final String counterpartName;
  final String milestoneId;
  final int order;
  final String title;
  final double amount;
  final String status;
  final bool isFunded;

  const KanbanItem({
    required this.contractId,
    required this.contractCode,
    required this.projectTitle,
    required this.counterpartName,
    required this.milestoneId,
    required this.order,
    required this.title,
    required this.amount,
    required this.status,
    required this.isFunded,
  });
}

class ContractsKanbanView extends StatefulWidget {
  final List<Map<String, dynamic>> contracts;
  final bool isClient;
  final Future<void> Function() onRefresh;
  final Function(String contractId) onFundContract;
  final Function(String milestoneId, String contractId) onApproveMilestone;
  final Function(String contractId) onSubmitDelivery;
  final Function(String contractId, String counterpartName) onBlindReview;

  const ContractsKanbanView({
    super.key,
    required this.contracts,
    required this.isClient,
    required this.onRefresh,
    required this.onFundContract,
    required this.onApproveMilestone,
    required this.onSubmitDelivery,
    required this.onBlindReview,
  });

  @override
  State<ContractsKanbanView> createState() => _ContractsKanbanViewState();
}

class _ContractsKanbanViewState extends State<ContractsKanbanView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedTabIndex = 0;
  String? _selectedContractId; // null = Todos los proyectos

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() => _selectedTabIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<KanbanItem> _extractAllItems() {
    final List<KanbanItem> items = [];

    for (final c in widget.contracts) {
      final contractId = (c['id'] ?? '').toString();
      if (_selectedContractId != null && contractId != _selectedContractId) {
        continue;
      }
      final contractCode = (c['code'] ?? contractId).toString();
      final projectTitle = (c['title'] ?? 'Proyecto').toString();
      final counterpartName = widget.isClient
          ? (c['freelancer']?['name'] ?? 'Freelancer').toString()
          : (c['client']?['name'] ?? 'Cliente').toString();

      final contractStatus = (c['status'] ?? 'DRAFT').toString().toUpperCase();
      final escrowBalance = (c['escrowBalance'] as num?)?.toDouble() ?? 0.0;
      final bool isContractFunded = contractStatus == 'FUNDED' ||
          contractStatus == 'IN_PROGRESS' ||
          contractStatus == 'COMPLETED' ||
          escrowBalance > 0;

      final rawMs = c['milestones'];
      if (rawMs is List) {
        for (final m in rawMs) {
          if (m is! Map) continue;
          final order = (m['order'] as num?)?.toInt() ?? 1;
          final mId = (m['id'] ?? 'ms_$order').toString();
          final title = (m['title'] ?? 'Historia $order').toString();
          final amount = (m['amount'] as num?)?.toDouble() ?? 0.0;
          final rawStatus = (m['status'] ?? 'UNFUNDED').toString().toUpperCase();

          final bool isPendingOrUnfunded = rawStatus == 'UNFUNDED' ||
              rawStatus == 'PENDING' ||
              rawStatus == 'PENDIENTE_DE_PAGO' ||
              rawStatus == 'DRAFT';
          final String effectiveStatus =
              (isContractFunded && isPendingOrUnfunded) ? 'FUNDED' : rawStatus;

          final bool isFunded = isContractFunded ||
              effectiveStatus == 'FUNDED' ||
              effectiveStatus == 'IN_PROGRESS' ||
              effectiveStatus == 'IN_REVIEW' ||
              effectiveStatus == 'COMPLETED' ||
              effectiveStatus == 'COMPLETADO';

          items.add(
            KanbanItem(
              contractId: contractId,
              contractCode: contractCode,
              projectTitle: projectTitle,
              counterpartName: counterpartName,
              milestoneId: mId,
              order: order,
              title: title,
              amount: amount,
              status: effectiveStatus,
              isFunded: isFunded,
            ),
          );
        }
      }
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final allItems = _extractAllItems();

    final todoItems = allItems.where((i) {
      final s = i.status;
      return s == 'UNFUNDED' || s == 'PENDING' || s == 'PENDIENTE_DE_PAGO' || s == 'DRAFT';
    }).toList();

    final inProgressItems = allItems.where((i) {
      final s = i.status;
      return s == 'FUNDED' || s == 'IN_PROGRESS' || s == 'EN_PROGRESO';
    }).toList();

    final inReviewItems = allItems.where((i) {
      final s = i.status;
      return s == 'IN_REVIEW' || s == 'REVISION_DE_EVIDENCIAS' || s == 'DELIVERED' || s == 'EN_REVISION';
    }).toList();

    final doneItems = allItems.where((i) {
      final s = i.status;
      return s == 'COMPLETED' || s == 'COMPLETADO' || s == 'APPROVED' || s == 'APROBADO';
    }).toList();

    return Column(
      children: [
        // Selector de proyecto si hay más de un contrato para no mezclar historias visualmente
        if (widget.contracts.length > 1)
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      'Todos (${widget.contracts.length})',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _selectedContractId == null
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                    selected: _selectedContractId == null,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.white,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _selectedContractId = null),
                  ),
                ),
                ...widget.contracts.map((c) {
                  final cId = (c['id'] ?? '').toString();
                  final cTitle = (c['title'] ?? c['code'] ?? 'Proyecto').toString();
                  final shortTitle = cTitle.length > 22
                      ? '${cTitle.substring(0, 22)}…'
                      : cTitle;
                  final isSel = _selectedContractId == cId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        shortTitle,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isSel ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedContractId = cId),
                    ),
                  );
                }),
              ],
            ),
          ),

        // TabBar superior de columnas Kanban
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.symmetric(horizontal: 12),
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            labelColor: Colors.white,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              _buildTabHeader(
                icon: Icons.pause_circle_outline,
                title: 'Por Iniciar',
                count: todoItems.length,
                isSelected: _selectedTabIndex == 0,
              ),
              _buildTabHeader(
                icon: Icons.code_rounded,
                title: 'En Desarrollo',
                count: inProgressItems.length,
                isSelected: _selectedTabIndex == 1,
              ),
              _buildTabHeader(
                icon: Icons.find_in_page_outlined,
                title: 'En Revisión',
                count: inReviewItems.length,
                isSelected: _selectedTabIndex == 2,
              ),
              _buildTabHeader(
                icon: Icons.check_circle_rounded,
                title: 'Completadas',
                count: doneItems.length,
                isSelected: _selectedTabIndex == 3,
              ),
            ],
          ),
        ),

        // Vistas de cada columna Kanban
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildKanbanColumn(
                columnTitle: 'Historias por Iniciar / Sin Fondeo',
                columnSubtitle: 'Esperando depósito de fondos en custodia Escrow',
                items: todoItems,
                emptyMessage: 'No hay historias pendientes de fondeo.',
                columnColor: Colors.orange,
                columnType: 0,
              ),
              _buildKanbanColumn(
                columnTitle: 'Historias en Desarrollo',
                columnSubtitle: 'Fondos asegurados en Escrow · Freelancer trabajando',
                items: inProgressItems,
                emptyMessage: 'No hay historias en desarrollo actualmente.',
                columnColor: Colors.blue,
                columnType: 1,
              ),
              _buildKanbanColumn(
                columnTitle: 'Historias en Revisión',
                columnSubtitle: 'Entregables recibidos esperando aprobación del cliente',
                items: inReviewItems,
                emptyMessage: 'No hay entregas pendientes de revisión.',
                columnColor: Colors.purple,
                columnType: 2,
              ),
              _buildKanbanColumn(
                columnTitle: 'Historias Completadas y Pagadas',
                columnSubtitle: 'Fondos liberados exitosamente al freelancer',
                items: doneItems,
                emptyMessage: 'Aún no se han completado historias de usuario.',
                columnColor: Colors.green,
                columnType: 3,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabHeader({
    required IconData icon,
    required String title,
    required int count,
    required bool isSelected,
  }) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(
            title,
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 12),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white.withOpacity(0.25) : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanColumn({
    required String columnTitle,
    required String columnSubtitle,
    required List<KanbanItem> items,
    required String emptyMessage,
    required MaterialColor columnColor,
    required int columnType,
  }) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            Center(
              child: Column(
                children: [
                  Icon(Icons.layers_clear_outlined, size: 54, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: AppColors.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _buildKanbanCard(item, columnColor, columnType);
        },
      ),
    );
  }

  Widget _buildKanbanCard(KanbanItem item, MaterialColor columnColor, int columnType) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: columnColor.shade200, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: columnColor.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera: Código de contrato y tag de Historia (H1, H2)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Historia #${item.order} · H${item.order}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    item.contractCode,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Título de la historia de usuario
            Text(
              item.title,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),

            // Proyecto
            Text(
              item.projectTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            // Desglose de Monto e Interlocutor
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.person_outline, size: 15, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.counterpartName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.grey.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: columnColor.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '\$${item.amount.toStringAsFixed(0)} USD',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: columnColor.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Botón de acción interactivo según la columna y el rol
            _buildActionButton(item, columnType),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(KanbanItem item, int columnType) {
    // Columna 0: Por Iniciar (Sin fondeo)
    if (columnType == 0) {
      if (widget.isClient) {
        return SizedBox(
          width: double.infinity,
          height: 38,
          child: ElevatedButton.icon(
            onPressed: () => widget.onFundContract(item.contractId),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
            label: Text(
              'Fondear Historia en Escrow',
              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        );
      } else {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_clock_outlined, size: 14, color: Colors.orange.shade800),
              const SizedBox(width: 6),
              Text(
                'Esperando fondeo del cliente',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange.shade900,
                ),
              ),
            ],
          ),
        );
      }
    }

    // Columna 1: En Desarrollo (Fondeada)
    if (columnType == 1) {
      if (!widget.isClient) {
        return SizedBox(
          width: double.infinity,
          height: 38,
          child: ElevatedButton.icon(
            onPressed: () => widget.onSubmitDelivery(item.contractId),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.upload_file_rounded, size: 16),
            label: Text(
              'Entregar Hito / Evidencias (HU-06)',
              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        );
      } else {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.engineering_outlined, size: 15, color: Colors.blue.shade800),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Freelancer desarrollando esta historia',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue.shade900,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    // Columna 2: En Revisión (Entregada)
    if (columnType == 2) {
      if (widget.isClient) {
        return SizedBox(
          width: double.infinity,
          height: 38,
          child: ElevatedButton(
            onPressed: () => widget.onApproveMilestone(item.milestoneId, item.contractId),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.fingerprint_rounded, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Validar y Aprobar con Biometría (HU-07)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.purple.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.hourglass_top_rounded, size: 14, color: Colors.purple.shade800),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Cliente revisando evidencias de entrega',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.purple.shade900,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    // Columna 3: Completadas y Pagadas
    return SizedBox(
      width: double.infinity,
      height: 38,
      child: OutlinedButton.icon(
        onPressed: () => widget.onBlindReview(item.contractId, item.counterpartName),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.green.shade600),
          foregroundColor: Colors.green.shade800,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: const Icon(Icons.star_outline_rounded, size: 16),
        label: Text(
          'Evaluación Ciega Mutua (HU-08)',
          style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
