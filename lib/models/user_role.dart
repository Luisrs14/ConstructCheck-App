enum UserRole {
  kiosco,
  capataz,
  admin;

  String get label {
    switch (this) {
      case UserRole.kiosco:
        return 'Modo Quiosco';
      case UserRole.capataz:
        return 'Capataz de Obra';
      case UserRole.admin:
        return 'Administrador';
    }
  }
}
