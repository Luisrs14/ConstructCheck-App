enum UserRole {
  kiosco,
  supervisor,
  admin;

  String get label {
    switch (this) {
      case UserRole.kiosco:
        return 'Trabajador';
      case UserRole.supervisor:
        return 'Supervisor';
      case UserRole.admin:
        return 'Administrador';
    }
  }
}
