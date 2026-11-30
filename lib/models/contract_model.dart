class MilestoneDelivery {
  final String? id;
  final String? deliverableHash;
  final String? fileUrl;
  final String? fileName;
  final String? repoUrl;
  final String? demoUrl;
  final String? notes;
  final DateTime? submittedAt;

  MilestoneDelivery({
    this.id,
    this.deliverableHash,
    this.fileUrl,
    this.fileName,
    this.repoUrl,
    this.demoUrl,
    this.notes,
    this.submittedAt,
  });

  factory MilestoneDelivery.fromJson(Map<String, dynamic> json) {
    return MilestoneDelivery(
      id: json['id']?.toString(),
      deliverableHash: json['deliverableHash'] ?? json['sha256'] ?? json['hash'],
      fileUrl: json['fileUrl'] ?? json['filePath'] ?? json['url'],
      fileName: json['fileName'] ?? json['originalName'] ?? 'entregable_tecnico.pdf',
      repoUrl: json['repoUrl'] ?? json['repositoryUrl'],
      demoUrl: json['demoUrl'],
      notes: json['notes'] ?? json['comments'],
      submittedAt: json['submittedAt'] != null
          ? DateTime.tryParse(json['submittedAt'].toString())
          : (json['createdAt'] != null
              ? DateTime.tryParse(json['createdAt'].toString())
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'deliverableHash': deliverableHash,
      'fileUrl': fileUrl,
      'fileName': fileName,
      'repoUrl': repoUrl,
      'demoUrl': demoUrl,
      'notes': notes,
      'submittedAt': submittedAt?.toIso8601String(),
    };
  }
}

class ContractMilestone {
  final String id;
  final int order;
  final String title;
  final String? description;
  final double amount;
  final String status; // TODO, IN_PROGRESS, IN_REVISION, APPROVED, REJECTED
  final DateTime? dueDate;
  final MilestoneDelivery? delivery;

  ContractMilestone({
    required this.id,
    required this.order,
    required this.title,
    this.description,
    required this.amount,
    required this.status,
    this.dueDate,
    this.delivery,
  });

  factory ContractMilestone.fromJson(Map<String, dynamic> json) {
    MilestoneDelivery? parsedDelivery;
    if (json['deliveries'] is List && (json['deliveries'] as List).isNotEmpty) {
      parsedDelivery = MilestoneDelivery.fromJson(json['deliveries'].first);
    } else if (json['delivery'] is Map<String, dynamic>) {
      parsedDelivery = MilestoneDelivery.fromJson(json['delivery']);
    } else if (json['deliverableHash'] != null || json['deliveryNotes'] != null || json['repoUrl'] != null) {
      parsedDelivery = MilestoneDelivery(
        deliverableHash: json['deliverableHash'],
        fileUrl: json['deliverableUrl'] ?? json['fileUrl'],
        fileName: json['fileName'] ?? 'entregable_hito.pdf',
        repoUrl: json['repoUrl'],
        demoUrl: json['demoUrl'],
        notes: json['deliveryNotes'] ?? json['notes'],
        submittedAt: json['deliverySubmittedAt'] != null
            ? DateTime.tryParse(json['deliverySubmittedAt'].toString())
            : null,
      );
    }

    return ContractMilestone(
      id: json['id']?.toString() ?? '',
      order: json['order'] is int ? json['order'] : int.tryParse(json['order']?.toString() ?? '1') ?? 1,
      title: json['title'] ?? 'Hito sin título',
      description: json['description'],
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0,
      status: (json['status'] ?? 'TODO').toString().toUpperCase(),
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      delivery: parsedDelivery,
    );
  }
}

class ContractModel {
  final String id;
  final String projectTitle;
  final String? projectDescription;
  final String clientName;
  final String? clientEmail;
  final String freelancerName;
  final String freelancerRole;
  final double totalAmount;
  final double escrowBalance;
  final String currency;
  final String status; // DRAFT, FUNDED, IN_PROGRESS, COMPLETED, DISPUTED
  final List<ContractMilestone> milestones;
  final DateTime? createdAt;
  final DateTime? fundedAt;

  ContractModel({
    required this.id,
    required this.projectTitle,
    this.projectDescription,
    required this.clientName,
    this.clientEmail,
    required this.freelancerName,
    required this.freelancerRole,
    required this.totalAmount,
    required this.escrowBalance,
    this.currency = 'USD',
    required this.status,
    required this.milestones,
    this.createdAt,
    this.fundedAt,
  });

  factory ContractModel.fromJson(Map<String, dynamic> json) {
    List<ContractMilestone> parsedMilestones = [];
    if (json['milestones'] is List) {
      parsedMilestones = (json['milestones'] as List)
          .map((m) => ContractMilestone.fromJson(m is Map<String, dynamic> ? m : {}))
          .toList();
    }

    // Nombres de cliente y freelancer con fallbacks amigables
    String client = 'Cliente FreelancerHub';
    String? email;
    if (json['client'] is Map) {
      final c = json['client'];
      final p = c['profile'];
      if (p != null) {
        client = '${p['firstName'] ?? ''} ${p['lastName'] ?? ''}'.trim();
      }
      email = c['email'];
      if (client.isEmpty) client = c['name'] ?? c['email'] ?? 'Cliente';
    } else if (json['clientName'] != null) {
      client = json['clientName'];
    }

    String freelancer = 'Mateo Villalobos';
    String freelancerRole = 'Arquitecto Full-Stack & Especialista Fintech';
    if (json['freelancer'] is Map) {
      final f = json['freelancer'];
      final p = f['profile'];
      if (p != null) {
        freelancer = '${p['firstName'] ?? ''} ${p['lastName'] ?? ''}'.trim();
        freelancerRole = p['professionalTitle'] ?? freelancerRole;
      }
      if (freelancer.isEmpty) freelancer = f['name'] ?? 'Especialista Freelance';
    } else if (json['freelancerName'] != null) {
      freelancer = json['freelancerName'];
      if (json['freelancerRole'] != null) freelancerRole = json['freelancerRole'];
    }

    String title = 'Plataforma E-Commerce B2B con Pagos en Custodia';
    String? desc;
    if (json['project'] is Map) {
      title = json['project']['title'] ?? title;
      desc = json['project']['description'];
    } else if (json['proposal'] is Map && json['proposal']['project'] is Map) {
      title = json['proposal']['project']['title'] ?? title;
      desc = json['proposal']['project']['description'];
    } else if (json['projectTitle'] != null) {
      title = json['projectTitle'];
    }

    return ContractModel(
      id: json['id']?.toString() ?? '',
      projectTitle: title,
      projectDescription: desc,
      clientName: client,
      clientEmail: email,
      freelancerName: freelancer,
      freelancerRole: freelancerRole,
      totalAmount: (json['totalAmount'] is num)
          ? (json['totalAmount'] as num).toDouble()
          : double.tryParse(json['totalAmount']?.toString() ?? '0') ?? 0.0,
      escrowBalance: (json['escrowBalance'] is num)
          ? (json['escrowBalance'] as num).toDouble()
          : double.tryParse(json['escrowBalance']?.toString() ?? '0') ?? 0.0,
      currency: json['currency'] ?? 'USD',
      status: (json['status'] ?? 'DRAFT').toString().toUpperCase(),
      milestones: parsedMilestones,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      fundedAt: json['fundedAt'] != null ? DateTime.tryParse(json['fundedAt'].toString()) : null,
    );
  }
}
