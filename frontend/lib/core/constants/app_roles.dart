enum AppRole {
  admin,
  teacher,
  student;

  static AppRole fromString(String value) {
    switch (value.toLowerCase()) {
      case 'admin':
        return AppRole.admin;
      case 'teacher':
        return AppRole.teacher;
      case 'student':
        return AppRole.student;
      default:
        throw ArgumentError('Unsupported role: $value');
    }
  }

  String get displayName {
    switch (this) {
      case AppRole.admin:
        return 'Administrator';
      case AppRole.teacher:
        return 'Teacher';
      case AppRole.student:
        return 'Student';
    }
  }

  String get dashboardRoute {
    switch (this) {
      case AppRole.admin:
        return '/admin';
      case AppRole.teacher:
        return '/teacher';
      case AppRole.student:
        return '/student';
    }
  }
}
