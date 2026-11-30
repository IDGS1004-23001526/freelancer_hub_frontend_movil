import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/contract_model.dart';
import '../../models/payment_method_model.dart';
import '../../services/contract_service.dart';
import '../../theme/app_colors.dart';

class ContractFundingScreen extends StatefulWidget {
  final ContractModel? initialContract;

  const ContractFundingScreen({super.key, this.initialContract});

  @override
  State<ContractFundingScreen> createState() => _ContractFundingScreenState();
}

class _ContractFundingScreenState extends State<ContractFundingScreen> {
  final ContractService _contractService = ContractService();

  List<ContractModel> _contracts = [];
  ContractModel? _selectedContract;
  List<PaymentMethodModel> _paymentMethods = [];
  String _selectedPaymentMethodId = 'card-default';

  bool _isLoading = true;
  bool _isProcessing = false;
  bool _autoStart = true;

  // Formulario de tarjeta rápida manual si el usuario no tiene una registrada
  final _cardNumberController = TextEditingController(text: '4829 4012 8841 9920');
  final _cardExpiryController = TextEditingController(text: '12/28');
  final _cardCvcController = TextEditingController(text: '•••');
  final _cardHolderController = TextEditingController(text: 'SOFIA RAMIREZ');

  // Comprobante generado
  Map<String, dynamic>? _generatedReceipt;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _cardExpiryController.dispose();
    _cardCvcController.dispose();
    _cardHolderController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    final contracts = await _contractService.getContracts();
    final cards = await _contractService.getPaymentMethods();

    if (mounted) {
      setState(() {
        _contracts = contracts;
        _paymentMethods = cards;

        if (widget.initialContract != null) {
          _selectedContract = contracts.firstWhere(
            (c) => c.id == widget.initialContract!.id,
            orElse: () => widget.initialContract!,
          );
        } else if (contracts.isNotEmpty) {
          // Preferir un contrato que esté en DRAFT o el primero disponible
          _selectedContract = contracts.firstWhere(
            (c) => c.status == 'DRAFT' || c.status == 'PENDING',
            orElse: () => contracts.first,
          );
        }

        if (cards.isNotEmpty) {
          _selectedPaymentMethodId = cards.first.id;
        }

        _isLoading = false;
      });
    }
  }

  double get _subtotal => _selectedContract?.totalAmount ?? 0.0;
  double get _serviceFee => _subtotal * 0.10; // 10% de tarifa de custodia Escrow
  double get _totalToDeposit => _subtotal + _serviceFee;

  String _getCardLast4() {
    if (_selectedPaymentMethodId == 'new-card') {
      final clean = _cardNumberController.text.replaceAll(' ', '');
      return clean.length >= 4 ? clean.substring(clean.length - 4) : '4829';
    }
    final card = _paymentMethods.firstWhere(
      (m) => m.id == _selectedPaymentMethodId,
      orElse: () => PaymentMethodModel(
        id: 'fallback',
        cardBrand: 'visa',
        last4: '4829',
        expMonth: 12,
        expYear: 2028,
        isDefault: true,
      ),
    );
    return card.last4;
  }

  void _showSecurityConfirmationDialog() {
    if (_selectedContract == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.shield_outlined, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Confirmar Retención',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estás por autorizar el depósito en garantía mediante custodia legal Escrow:',
                style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildConfirmRow('Especialista:', _selectedContract!.freelancerName),
                    const Divider(height: 14),
                    _buildConfirmRow('Total a retener:', '\$${_totalToDeposit.toStringAsFixed(2)} USD'),
                    const Divider(height: 14),
                    _buildConfirmRow('Método de cobro:', 'Tarjeta terminada en •••• ${_getCardLast4()}'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_clock_outlined, size: 16, color: AppColors.accentGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Los fondos NO se transfieren al freelancer de inmediato. Quedan congelados hasta que revises y apruebes cada hito.',
                      style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancelar',
                style: GoogleFonts.poppins(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _processEscrowDeposit();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: Text(
                'Autorizar y Retener',
                style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConfirmRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  Future<void> _processEscrowDeposit() async {
    if (_selectedContract == null) return;

    setState(() => _isProcessing = true);

    final cardLast4 = _getCardLast4();
    final result = await _contractService.fundContractEscrow(
      contractId: _selectedContract!.id,
      paymentMethod: 'Tarjeta de Crédito / Débito (•••• $cardLast4)',
      cardLast4: cardLast4,
      autoStart: _autoStart,
    );

    if (!mounted) return;

    setState(() {
      _isProcessing = false;
      if (result['success'] == true) {
        // Generar comprobante digital para visualización o descarga
        final now = DateTime.now();
        _generatedReceipt = {
          'receiptId': 'REC-ESCROW-${now.millisecondsSinceEpoch.toString().substring(5)}',
          'transactionId': 'TX-VAULT-256-${_selectedContract!.id.substring(0, 8)}',
          'contractId': _selectedContract!.id,
          'projectTitle': _selectedContract!.projectTitle,
          'clientName': _selectedContract!.clientName,
          'freelancerName': _selectedContract!.freelancerName,
          'subtotal': _subtotal,
          'serviceFee': _serviceFee,
          'totalDeposited': _totalToDeposit,
          'cardLast4': cardLast4,
          'date': now.toIso8601String(),
        };

        // Actualizar estado local del contrato
        _selectedContract = ContractModel(
          id: _selectedContract!.id,
          projectTitle: _selectedContract!.projectTitle,
          clientName: _selectedContract!.clientName,
          freelancerName: _selectedContract!.freelancerName,
          freelancerRole: _selectedContract!.freelancerRole,
          totalAmount: _selectedContract!.totalAmount,
          escrowBalance: _totalToDeposit,
          status: 'IN_PROGRESS',
          milestones: _selectedContract!.milestones,
        );
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: result['success'] == true ? AppColors.accentGreen : Colors.redAccent,
        content: Text(
          result['message'] ?? (result['success'] == true ? 'Fondos retenidos en Escrow' : 'Error en fondeo'),
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  void _showDigitalReceiptModal() {
    if (_generatedReceipt == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F5E9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle, color: AppColors.accentGreen, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comprobante Digital Oficial',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                        Text(
                          'Depósito de Fondos en Custodia Escrow',
                          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildReceiptRow('Folio Certificado:', _generatedReceipt!['receiptId']),
                    const Divider(height: 16),
                    _buildReceiptRow('Transacción Hash:', _generatedReceipt!['transactionId']),
                    const Divider(height: 16),
                    _buildReceiptRow('Proyecto:', _generatedReceipt!['projectTitle']),
                    const Divider(height: 16),
                    _buildReceiptRow('Especialista:', _generatedReceipt!['freelancerName']),
                    const Divider(height: 16),
                    _buildReceiptRow('Subtotal Trabajo:', '\$${(_generatedReceipt!['subtotal'] as double).toStringAsFixed(2)} USD'),
                    const Divider(height: 16),
                    _buildReceiptRow('Comisión Escrow (10%):', '\$${(_generatedReceipt!['serviceFee'] as double).toStringAsFixed(2)} USD'),
                    const Divider(height: 16),
                    _buildReceiptRow(
                      'TOTAL RETENIDO:',
                      '\$${(_generatedReceipt!['totalDeposited'] as double).toStringAsFixed(2)} USD',
                      isBold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user, color: AppColors.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Certificado digital criptográfico emitido conforme a la HU-05 (FLH-FE-ESCROW).',
                        style: GoogleFonts.poppins(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _generatedReceipt.toString()));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Datos del comprobante copiados al portapapeles')),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text('Copiar Datos', style: GoogleFonts.poppins(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppColors.accentGreen,
                            content: Text('Comprobante descargado en formato PDF seguro'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      icon: const Icon(Icons.download, size: 16, color: Colors.white),
                      label: Text('Descargar PDF', style: GoogleFonts.poppins(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReceiptRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: isBold ? AppColors.primary : AppColors.textPrimary,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Fondeo de Custodia Escrow',
          style: GoogleFonts.poppins(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Selector de Contrato (si hay varios)
              if (_contracts.length > 1) ...[
                Text(
                  'Seleccionar Contrato Formalizado:',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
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
                            _generatedReceipt = null;
                          });
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Tarjeta Resumen Legal del Acuerdo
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
                            color: _selectedContract?.status == 'IN_PROGRESS' || _selectedContract?.status == 'FUNDED'
                                ? const Color(0xFFE8F5E9)
                                : AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _selectedContract?.status == 'IN_PROGRESS' || _selectedContract?.status == 'FUNDED'
                                    ? Icons.check_circle_outline
                                    : Icons.hourglass_top,
                                size: 14,
                                color: _selectedContract?.status == 'IN_PROGRESS' || _selectedContract?.status == 'FUNDED'
                                    ? AppColors.accentGreen
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _selectedContract?.status == 'IN_PROGRESS'
                                    ? 'FONDEADO & EN EJECUCIÓN'
                                    : (_selectedContract?.status == 'FUNDED' ? 'FONDEADO' : 'PENDIENTE DE FONDEO'),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedContract?.status == 'IN_PROGRESS' || _selectedContract?.status == 'FUNDED'
                                      ? AppColors.accentGreen
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Contrato #${_selectedContract?.id.substring(0, 8) ?? 'N/A'}',
                          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _selectedContract?.projectTitle ?? 'Proyecto Freelance',
                      style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person_pin, size: 18, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${_selectedContract?.freelancerName} (${_selectedContract?.freelancerRole})',
                            style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Calendario de Hitos
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Calendario de Hitos Acordados',
                          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        Text(
                          '${_selectedContract?.milestones.length ?? 0} entregables',
                          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...(_selectedContract?.milestones ?? []).map((m) {
                      final isApproved = m.status == 'APPROVED';
                      final isInRevision = m.status == 'IN_REVISION';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isApproved
                                ? AppColors.accentGreen.withValues(alpha: 0.3)
                                : (isInRevision ? Colors.orange.withValues(alpha: 0.3) : AppColors.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isApproved
                                    ? const Color(0xFFE8F5E9)
                                    : (isInRevision ? const Color(0xFFFFF3E0) : Colors.white),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '#${m.order}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isApproved
                                      ? AppColors.accentGreen
                                      : (isInRevision ? Colors.orange : AppColors.primary),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.title,
                                    style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                  ),
                                  if (m.description != null)
                                    Text(
                                      m.description!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '\$${m.amount.toStringAsFixed(0)} USD',
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Selector de Método de Pago Registrado o Nueva Tarjeta
              Text(
                'Método de Pago para la Retención',
                style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 10),

              // Tarjetas guardadas
              ..._paymentMethods.map((pm) {
                final isSelected = _selectedPaymentMethodId == pm.id;
                return GestureDetector(
                  onTap: () => setState(() => _selectedPaymentMethodId = pm.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : AppColors.border,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: isSelected ? AppColors.primary : AppColors.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.credit_card, color: AppColors.primary, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${pm.cardBrand.toUpperCase()} Corporativa (•••• ${pm.last4})',
                                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Vence ${pm.expMonth.toString().padLeft(2, '0')}/${pm.expYear} • Protección PCI-DSS',
                                style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (pm.isDefault)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Principal',
                              style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),

              // Opción de Nueva Tarjeta
              GestureDetector(
                onTap: () => setState(() => _selectedPaymentMethodId = 'new-card'),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _selectedPaymentMethodId == 'new-card' ? AppColors.primary : AppColors.border,
                      width: _selectedPaymentMethodId == 'new-card' ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _selectedPaymentMethodId == 'new-card' ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: _selectedPaymentMethodId == 'new-card' ? AppColors.primary : AppColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.add_card, color: AppColors.primary, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        'Ingresar otra tarjeta de crédito o débito',
                        style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),

              // Formulario rápido de tarjeta (si seleccionó nueva)
              if (_selectedPaymentMethodId == 'new-card') ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _cardHolderController,
                        decoration: InputDecoration(
                          labelText: 'Nombre del Titular',
                          labelStyle: GoogleFonts.poppins(fontSize: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _cardNumberController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Número de Tarjeta (16 dígitos)',
                          labelStyle: GoogleFonts.poppins(fontSize: 12),
                          prefixIcon: const Icon(Icons.credit_card),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _cardExpiryController,
                              decoration: InputDecoration(
                                labelText: 'Expiración (MM/AA)',
                                labelStyle: GoogleFonts.poppins(fontSize: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _cardCvcController,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'CVC / CVV',
                                labelStyle: GoogleFonts.poppins(fontSize: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 16),

              // Desglose Financiero Transparente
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
                    Text(
                      'Desglose Financiero Transparente',
                      style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 14),
                    _buildFinancialRow('Monto del Trabajo Acordado:', '\$${_subtotal.toStringAsFixed(2)} USD'),
                    const SizedBox(height: 8),
                    _buildFinancialRow(
                      'Tarifa de Servicio Escrow (10%):',
                      '+\$${_serviceFee.toStringAsFixed(2)} USD',
                      tooltip: 'Protección legal, mediación y garantía de retención en bóveda neutral.',
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total a Retener en Bóveda:',
                          style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                        Text(
                          '\$${_totalToDeposit.toStringAsFixed(2)} USD',
                          style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Este monto se mantendrá en custodia blindada y se liquidará de forma fraccionada conforme apruebes cada hito.',
                      style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Botón de Acción Principal o Comprobante
              if (_generatedReceipt != null) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _showDigitalReceiptModal,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentGreen,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.receipt_long, color: Colors.white),
                    label: Text(
                      'Ver Comprobante Digital del Depósito',
                      style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isProcessing ? null : _showSecurityConfirmationDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    elevation: 0,
                  ),
                  icon: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.shield_outlined, color: Colors.white),
                  label: Text(
                    _isProcessing ? 'Procesando Retención Segura...' : 'Autorizar y Depositar en Custodia',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinancialRow(String label, String value, {String? tooltip}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text(label, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
            if (tooltip != null) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: tooltip,
                child: const Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
        Text(value, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      ],
    );
  }
}
