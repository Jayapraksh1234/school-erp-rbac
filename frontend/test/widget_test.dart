// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:school_erp_rbac/core/constants/app_roles.dart';

void main() {
  test('AppRole maps backend role strings correctly', () {
    expect(AppRole.fromString('admin'), AppRole.admin);
    expect(AppRole.fromString('teacher'), AppRole.teacher);
    expect(AppRole.fromString('student'), AppRole.student);
    expect(AppRole.admin.dashboardRoute, '/admin');
    expect(AppRole.teacher.dashboardRoute, '/teacher');
    expect(AppRole.student.dashboardRoute, '/student');
  });
}