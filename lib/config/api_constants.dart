class ApiConstants {
  // En Android Emulator usar 10.0.2.2, en iOS simulator localhost, o IP de red local
  // Nota: El backend de FreelancerHub corre en puerto 4000 con prefijo /api/v1
  static const String serverHost = 'http://10.0.2.2:4000';
  static const String baseUrl = '$serverHost/api/v1';

  // Endpoints de autenticación
  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';

  // Endpoints de usuario / perfil
  static const String profile = '$baseUrl/profile';
  static const String updateAvatar = '$baseUrl/profile/avatar';

  // Endpoints de contratos y custodia Escrow (HU-05)
  static const String contracts = '$baseUrl/contracts';
  static String contractDetail(String id) => '$baseUrl/contracts/$id';
  static String fundContract(String id) => '$baseUrl/contracts/$id/fund';

  // Endpoints de hitos, entregables y aprobaciones (HU-06 / HU-07)
  static const String milestones = '$baseUrl/milestones';
  static String submitDelivery(String milestoneId) => '$baseUrl/milestones/$milestoneId/deliveries';
  static String approveMilestone(String milestoneId) => '$baseUrl/milestones/$milestoneId/approve';
  static String requestCorrections(String milestoneId) => '$baseUrl/milestones/$milestoneId/corrections';

  // Endpoints de métodos de pago (FREEL-31 / PAY-01)
  static const String paymentMethods = '$baseUrl/payment-methods';
}
