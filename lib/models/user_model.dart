class UserModel {
  final int id;
  final String name;
  final String phone;
  final String? email;
  final String? imageUrl;
  final String role;
  final double walletBalance;
  final double walletGrossBalance;
  final double walletLockedBalance;
  final String? deviceUuid;
  final bool hasActivePlan;
  final bool appPremiumEnforced;

  UserModel({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.imageUrl,
    required this.role,
    required this.walletBalance,
    this.walletGrossBalance = 0.0,
    this.walletLockedBalance = 0.0,
    this.deviceUuid,
    this.hasActivePlan = false,
    this.appPremiumEnforced = true,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final available = (json['wallet_available'] ?? json['wallet_balance'] as num?)?.toDouble() ?? 0.0;
    final gross = (json['wallet_gross'] ?? json['wallet_balance'] as num?)?.toDouble() ?? available;
    final locked = (json['wallet_locked'] as num?)?.toDouble() ?? 0.0;

    return UserModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      email: json['email'],
      imageUrl: json['image_url'] ?? json['avatar_url'] ?? json['image'],
      role: json['role'] ?? 'student',
      walletBalance: available,
      walletGrossBalance: gross,
      walletLockedBalance: locked,
      deviceUuid: json['device_uuid'],
      hasActivePlan: json['has_active_plan'] == true,
      appPremiumEnforced: json['app_premium_enforced'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'image_url': imageUrl,
    'role': role,
    'wallet_balance': walletBalance,
    'wallet_available': walletBalance,
    'wallet_gross': walletGrossBalance,
    'wallet_locked': walletLockedBalance,
    'device_uuid': deviceUuid,
    'has_active_plan': hasActivePlan,
    'app_premium_enforced': appPremiumEnforced,
  };
}