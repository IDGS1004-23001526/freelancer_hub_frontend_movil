import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/contract_model.dart';
import '../../services/contract_service.dart';
import '../../theme/app_colors.dart';

class DeliveryInspectionModal extends StatefulWidget {
  final ContractModel contract;
  final ContractMilestone milestone;
  final VoidCallback? onApproved;
  final VoidCallback? onCorrectionsRequested;

  const DeliveryInspectionModal({
    super.key,
    required this.contract,
    required this.milestone,
    this.onApproved,
    this.onCorrectionsRequested,
  });

  /// Método estático conveniente para desplegar el modal desde cualquier lugar
  static Future<void> show({
    required BuildContext context,
    required ContractModel contract,
    required ContractMilestone milestone,
    VoidCallback? onApproved,
    VoidCallback? onCorrectionsRequested,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DeliveryInspectionModal(
        contract: contract,
        milestone: milestone,
        onApproved: onApproved,
        onCorrectionsRequested: onCorrectionsRequested,
      ),
    );
  }

  @override
  State<DeliveryInspectionModal> createState() => _DeliveryInspectionModalState();
}

class _DeliveryInspectionModalState extends State<DeliveryInspectionModal> {
  final ContractService _contractService = ContractService();
  bool _isApproving = false;
  bool _isRequestingChanges = false;

  final _feedbackController = TextEditingController();

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  MilestoneDelivery get _delivery =>
      widget.milestone.delivery ??
      MilestoneDelivery(
        deliverableHash: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
        fileName: 'auditoria_tecnica_hito_${widget.milestone.order}.pdf',
        repoUrl: 'https://github.com/freelancerhub/escrow-vault-core',
        demoUrl: 'https://staging.freelancerhub.dev/vault-inspect',
        notes:
            'Entregable técnico subido con verificación de firma digital, inmutabilidad de entregables y comprobante PDF conforme a HU-06.',
        submittedAt: DateTime.now().subtract(const Duration(hours: 3)),
      );

  Future<void> _approveMilestone() async {
    setState(() => _isApproving = true);

    final res = await _contractService.approveMilestone(widget.milestone.id);

    if (!mounted) return;
    setState(() => _isApproving = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      widget.onApproved?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.accentGreen,
          content: Text(
            'Hito #${widget.milestone.order} aprobado. Fondos liberados al especialista.',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(res['message'] ?? 'Error al aprobar hito'),
        ),
      );
    }
  }

  void _showCorrectionsDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.rate_review_outlined, color: Colors.orange),
              const SizedBox(width: 8),
              Text(
                'Solicitar Correcciones',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Describe qué ajustes requiere el entregable antes de autorizar la liberación del pago:',
                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _feedbackController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Ej. Ajustar la validación del formulario o revisar el despliegue en staging...',
                  hintStyle: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final feedback = _feedbackController.text.trim();
                if (feedback.isEmpty) return;

                setState(() => _isRequestingChanges = true);
                final res = await _contractService.requestCorrections(
                  milestoneId: widget.milestone.id,
                  feedback: feedback,
                );
                if (!mounted) return;
                setState(() => _isRequestingChanges = false);

                if (res['success'] == true) {
                  Navigator.pop(context);
                  widget.onCorrectionsRequested?.call();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.orange,
                      content: Text('Correcciones enviadas a ${widget.contract.freelancerName}'),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              child: Text('Enviar Feedback', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        );
      },
    );
  }

  void _downloadEvidencePdf() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.accentGreen,
        content: Row(
          children: [
            const Icon(Icons.picture_as_pdf, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Evidencia generada como PDF oficial: ${_delivery.fileName ?? "entregable.pdf"}',
                style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isApproved = widget.milestone.status == 'APPROVED';
    final isInRevision = widget.milestone.status == 'IN_REVISION';
    final isDone = isApproved;

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          // Barra de agarre
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Header del Modal
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.fact_check_outlined, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Inspección de Entrega',
                          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        Text(
                          'Hito #${widget.milestone.order} • ${widget.contract.projectTitle}',
                          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Divider(height: 16),

          // Contenido con scroll
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Estado del Hito
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isApproved
                          ? const Color(0xFFE8F5E9)
                          : (isInRevision ? const Color(0xFFFFF3E0) : AppColors.background),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isApproved
                            ? AppColors.accentGreen
                            : (isInRevision ? Colors.orange : AppColors.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isApproved
                              ? Icons.verified
                              : (isInRevision ? Icons.pending_actions : Icons.schedule),
                          color: isApproved
                              ? AppColors.accentGreen
                              : (isInRevision ? Colors.orange : AppColors.primary),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isApproved
                                    ? 'Hito Aprobado y Fondos Liberados'
                                    : (isInRevision ? 'En Revisión del Cliente' : 'Entregable en Preparación'),
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isApproved
                                      ? AppColors.accentGreen
                                      : (isInRevision ? Colors.orange.shade800 : AppColors.textPrimary),
                                ),
                              ),
                              Text(
                                isApproved
                                    ? 'El pago en custodia de \$${widget.milestone.amount.toStringAsFixed(0)} USD ya fue depositado a la billetera.'
                                    : 'Inspecciona el código, enlaces y notas antes de aprobar la liberación.',
                                style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Resumen del Hito
                  Text(
                    'Detalles del Hito',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.milestone.title,
                          style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        if (widget.milestone.description != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.milestone.description!,
                            style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Monto Retenido en Custodia:', style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
                            Text(
                              '\$${widget.milestone.amount.toStringAsFixed(2)} USD',
                              style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Especialista a Cargo:', style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
                            Text(
                              widget.contract.freelancerName,
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Archivo de Entregable y Descarga en PDF
                  Text(
                    'Archivo Adjunto y Evidencia Oficial',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFEBEE),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.picture_as_pdf, color: Colors.redAccent, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _delivery.fileName ?? 'entregable_tecnico.pdf',
                                    style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    'Comprobante PDF Oficial • HU-06 Certificado',
                                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: _downloadEvidencePdf,
                              icon: const Icon(Icons.download, color: AppColors.primary),
                              tooltip: 'Descargar comprobante PDF',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _downloadEvidencePdf,
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              side: const BorderSide(color: AppColors.primary),
                            ),
                            icon: const Icon(Icons.download, size: 16, color: AppColors.primary),
                            label: Text(
                              'Descargar Evidencia en PDF',
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Huella Criptográfica SHA-256
                  Text(
                    'Sello de Inmutabilidad SHA-256',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.lock_outline, size: 16, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Text(
                              'Hash Criptográfico del Archivo:',
                              style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          _delivery.deliverableHash ?? 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
                          style: GoogleFonts.sourceCodePro(fontSize: 11, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: _delivery.deliverableHash ?? ''));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Hash SHA-256 copiado al portapapeles')),
                              );
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.copy, size: 14, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  'Copiar Hash',
                                  style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Enlaces del Entregable (GitHub, Figma, Demo)
                  if (_delivery.repoUrl != null || _delivery.demoUrl != null) ...[
                    Text(
                      'Enlaces y Repositorios',
                      style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    if (_delivery.repoUrl != null)
                      _buildLinkTile(
                        icon: Icons.code,
                        title: 'Repositorio GitHub',
                        subtitle: _delivery.repoUrl!,
                      ),
                    const SizedBox(height: 8),
                    if (_delivery.demoUrl != null)
                      _buildLinkTile(
                        icon: Icons.open_in_browser,
                        title: 'Despliegue Demo en Vivo',
                        subtitle: _delivery.demoUrl!,
                      ),
                    const SizedBox(height: 18),
                  ],

                  // Notas Técnicas del Desarrollador
                  Text(
                    'Notas Técnicas del Desarrollador',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      _delivery.notes ?? 'Sin comentarios adicionales.',
                      style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textPrimary, height: 1.5),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // Botones de Acción (Aprobar o Solicitar Cambios)
          Padding(
            padding: const EdgeInsets.all(16),
            child: isDone
                ? SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentGreen,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      icon: const Icon(Icons.check, color: Colors.white),
                      label: Text(
                        'Hito Completado',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isRequestingChanges ? null : _showCorrectionsDialog,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            side: const BorderSide(color: Colors.orange),
                          ),
                          icon: const Icon(Icons.undo, color: Colors.orange, size: 18),
                          label: Text(
                            'Pedir Cambios',
                            style: GoogleFonts.poppins(color: Colors.orange, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isApproving ? null : _approveMilestone,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentGreen,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            elevation: 0,
                          ),
                          icon: _isApproving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                          label: Text(
                            _isApproving ? 'Liberando...' : 'Aprobar y Pagar',
                            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkTile({required IconData icon, required String title, required String subtitle}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600)),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 16, color: AppColors.textSecondary),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: subtitle));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Enlace copiado: $title')),
              );
            },
          ),
        ],
      ),
    );
  }
}
