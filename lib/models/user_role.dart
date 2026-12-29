enum UserRole {
  kiosco,
  supervisor,
  admin,
  dev;

  String get label {
    switch (this) {
      case UserRole.kiosco:
        return 'Trabajador';
      case UserRole.supervisor:
        return 'Supervisor';
      case UserRole.admin:
        return 'Administrador';
      case UserRole.dev:
        return 'Desarrollador';
    }
  }
}
