import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/convocatoria.dart';
import '../../services/convocatoria_service.dart';
import '../../services/proposal_service.dart';
import '../../theme/app_colors.dart';
import '../convocatorias/project_proposals_screen.dart';

/// Pantalla para que el Cliente revise los candidatos y postulaciones recibidas
/// para sus convocatorias y proyectos publicados.
class ClientCandidatesScreen extends StatefulWidget {
  const ClientCandidatesScreen({super.key});

  @override
  State<ClientCandidatesScreen> createState() => _ClientCandidatesScreenState();
}

class _ClientCandidatesScreenState extends State<ClientCandidatesScreen> {
  final ConvocatoriaService _convocatoriaService = ConvocatoriaService();
  final ProposalService _proposalService = ProposalService();
  bool _isLoading = true;
  List<Convocatoria> _projects = [];
  Map<String, List<CandidateProposal>> _proposalsByProject = {};

  @override
  void initState() {
    super.initState();
    _loadCandidatesData();
  }

  Future<void> _loadCandidatesData() async {
    setState(() => _isLoading = true);
    try {
      final res = await _convocatoriaService.getConvocatorias();
      final projects = res.convocatorias;
      final Map<String, List<CandidateProposal>> proposalsMap = {};

      for (final p in projects) {
        final list = await _proposalService.getProposalsByProject(p.id);
        if (list.isNotEmpty) {
          proposalsMap[p.id] = list;
        }
      }

      if (mounted) {
        setState(() {
          _projects = projects;
          _proposalsByProject = proposalsMap;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Candidatos y Propuestas',
          style: GoogleFonts.poppins(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            onPressed: _loadCandidatesData,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadCandidatesData,
              child: _projects.isEmpty
                  ? _buildEmptyState(
                      'No tienes proyectos publicados',
                      'Publica una nueva convocatoria para empezar a recibir propuestas de freelancers.',
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12, top: 4),
                          child: Text(
                            'Selecciona un proyecto para evaluar candidatos y aceptar hitos:',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        ..._projects.map((project) {
                          final count = _proposalsByProject[project.id]?.length ?? 0;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProjectProposalsScreen(project: project),
                                  ),
                                ).then((_) => _loadCandidatesData());
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          radius: 20,
                                          backgroundColor: AppColors.primaryLight,
                                          child: Text(
                                            project.companyInitial,
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                project.title,
                                                style: GoogleFonts.poppins(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Presupuesto: ${project.budgetFormatted}',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: count > 0
                                                ? AppColors.primary.withOpacity(0.1)
                                                : Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            count == 1 ? '1 candidato' : '$count candidatos',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: count > 0 ? AppColors.primary : AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          project.duration,
                                          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              'Ver postulaciones',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.primary),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
            ),
    );
  }

  Widget _buildEmptyState(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
