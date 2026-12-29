import 'package:cloud_firestore/cloud_firestore.dart';

/// B2B company licensing metadata stored in `companies/{companyId}`.
/// Read-only on client (protected by Firestore Security Rules to prevent tampering).
class CompanyLicenseModel {
  final String companyId;
  final String nombre;
  final String licensePlan; // 'starter' | 'pro' | 'enterprise'
  final String licenseStatus; // 'active' | 'trial' | 'suspended' | 'expired'
  final bool isActive;
  final int maxEmployees;
  final DateTime expirationDate;
  final double basePriceMxn;
  final double ivaRate;

  const CompanyLicenseModel({
    required this.companyId,
    required this.nombre,
    required this.licensePlan,
    required this.licenseStatus,
    required this.isActive,
    required this.maxEmployees,
    required this.expirationDate,
    this.basePriceMxn = 2490.0,
    this.ivaRate = 0.16,
  });

  static CompanyLicenseModel defaultActive({
    String companyId = 'company_default',
  }) {
    return CompanyLicenseModel(
      companyId: companyId,
      nombre: 'ConstructCheck Operación B2B',
      licensePlan: 'pro',
      licenseStatus: 'active',
      isActive: true,
      maxEmployees: 150,
      expirationDate: DateTime.now().add(const Duration(days: 365)),
      basePriceMxn: 2490.0,
      ivaRate: 0.16,
    );
  }

  bool get isExpired => DateTime.now().isAfter(expirationDate);

  bool get isValidForOperations =>
      isActive &&
      !isExpired &&
      (licenseStatus == 'active' || licenseStatus == 'trial');

  bool canAddEmployee(int currentActiveCount) =>
      isValidForOperations && currentActiveCount < maxEmployees;

  int get daysRemaining {
    final diff = expirationDate.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  String get planLabel {
    switch (licensePlan.toLowerCase()) {
      case 'starter':
        return 'Plan Starter';
      case 'enterprise':
        return 'Plan Enterprise';
      default:
        return 'Plan Pro B2B';
    }
  }

  factory CompanyLicenseModel.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      if (raw is String) {
        return DateTime.tryParse(raw) ??
            DateTime.now().add(const Duration(days: 365));
      }
      return DateTime.now().add(const Duration(days: 365));
    }

    return CompanyLicenseModel(
      companyId: id,
      nombre: (map['nombre'] ?? 'Empresa ConstructCheck').toString(),
      licensePlan: (map['licensePlan'] ?? 'pro').toString(),
      licenseStatus: (map['licenseStatus'] ?? 'active').toString(),
      isActive: map['isActive'] as bool? ?? true,
      maxEmployees: (map['maxEmployees'] as num?)?.toInt() ?? 150,
      expirationDate: parseDate(map['expirationDate']),
      basePriceMxn: (map['basePriceMxn'] as num?)?.toDouble() ?? 2490.0,
      ivaRate: (map['ivaRate'] as num?)?.toDouble() ?? 0.16,
    );
  }
}
