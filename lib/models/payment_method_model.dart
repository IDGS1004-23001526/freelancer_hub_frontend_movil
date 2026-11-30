class PaymentMethodModel {
  final String id;
  final String cardBrand;
  final String last4;
  final int expMonth;
  final int expYear;
  final bool isDefault;
  final DateTime? createdAt;

  PaymentMethodModel({
    required this.id,
    required this.cardBrand,
    required this.last4,
    required this.expMonth,
    required this.expYear,
    required this.isDefault,
    this.createdAt,
  });

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    return PaymentMethodModel(
      id: json['id']?.toString() ?? '',
      cardBrand: json['cardBrand']?.toString().toLowerCase() ?? 'visa',
      last4: json['last4']?.toString() ?? '4242',
      expMonth: json['expMonth'] is int ? json['expMonth'] : int.tryParse(json['expMonth']?.toString() ?? '12') ?? 12,
      expYear: json['expYear'] is int ? json['expYear'] : int.tryParse(json['expYear']?.toString() ?? '2028') ?? 2028,
      isDefault: json['isDefault'] == true,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cardBrand': cardBrand,
      'last4': last4,
      'expMonth': expMonth,
      'expYear': expYear,
      'isDefault': isDefault,
    };
  }
}
