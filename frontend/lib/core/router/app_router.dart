import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../screens/admin/admin_dashboard_screen.dart';
import '../../screens/login_screen.dart';
import '../../screens/student/student_dashboard_screen.dart';
import '../../screens/teacher/teacher_dashboard_screen.dart';
import '../constants/app_roles.dart';

GoRouter buildAppRouter(AuthProvider authProvider) {
  return GoRouter(
    initialLocation: '/login',
    refreshListenable: authProvider,
    redirect: (context, state) {
      if (!authProvider.isInitialized) return null;

      final isLoggingIn = state.matchedLocation == '/login';
      final user = authProvider.user;

      if (user == null) {
        return isLoggingIn ? null : '/login';
      }

      // Authenticated users cannot stay on /login
      if (isLoggingIn) {
        return user.role.dashboardRoute;
      }

      // Role-based route guard (mirrors strict backend enforcement)
      final loc = state.matchedLocation;
      if (loc.startsWith('/admin') && user.role != AppRole.admin) {
        return user.role.dashboardRoute;
      }
      if (loc.startsWith('/teacher') && user.role != AppRole.teacher) {
        return user.role.dashboardRoute;
      }
      if (loc.startsWith('/student') && user.role != AppRole.student) {
        return user.role.dashboardRoute;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/teacher',
        builder: (context, state) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: '/student',
        builder: (context, state) => const StudentDashboardScreen(),
      ),
    ],
  );
}
