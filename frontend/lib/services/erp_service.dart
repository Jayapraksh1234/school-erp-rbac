import '../core/network/api_client.dart';
import '../models/school_models.dart';
import '../models/user_model.dart';

class ErpService {
  final ApiClient _apiClient;

  ErpService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  // ---- Admin ----
  Future<AdminStats> getAdminStats() async {
    final data = await _apiClient.get('/admin/stats') as Map<String, dynamic>;
    return AdminStats.fromJson(data);
  }

  Future<List<UserModel>> getUsers({String? role}) async {
    final data = await _apiClient.get(
      '/admin/users',
      queryParams: role != null ? {'role': role} : null,
    ) as List;
    return data.map((e) => UserModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<UserModel> createUser({
    required String email,
    required String fullName,
    required String password,
    required String role,
  }) async {
    final data = await _apiClient.post('/admin/users', {
      'email': email.trim(),
      'full_name': fullName.trim(),
      'password': password,
      'role': role,
    }) as Map<String, dynamic>;
    return UserModel.fromJson(data);
  }

  Future<UserModel> toggleUserStatus(int userId, bool isActive) async {
    final data = await _apiClient.patch(
      '/admin/users/$userId/status',
      {'is_active': isActive},
    ) as Map<String, dynamic>;
    return UserModel.fromJson(data);
  }

  Future<List<ClassroomModel>> getAdminClassrooms() async {
    final data = await _apiClient.get('/admin/classrooms') as List;
    return data.map((e) => ClassroomModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ClassroomModel> createClassroom({
    required String name,
    required String subject,
    required int teacherId,
    String academicYear = '2026-2027',
  }) async {
    final data = await _apiClient.post('/admin/classrooms', {
      'name': name.trim(),
      'subject': subject.trim(),
      'academic_year': academicYear,
      'teacher_id': teacherId,
    }) as Map<String, dynamic>;
    return ClassroomModel.fromJson(data);
  }

  // ---- Teacher ----
  Future<TeacherStats> getTeacherStats() async {
    final data = await _apiClient.get('/teacher/stats') as Map<String, dynamic>;
    return TeacherStats.fromJson(data);
  }

  Future<List<ClassroomModel>> getTeacherClassrooms() async {
    final data = await _apiClient.get('/teacher/classrooms') as List;
    return data.map((e) => ClassroomModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<StudentRosterItem>> getClassroomStudents(int classroomId) async {
    final data = await _apiClient.get('/teacher/classrooms/$classroomId/students') as List;
    return data
        .map((e) => StudentRosterItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TeacherStudentDetail> getStudentDetail(int classroomId, int studentId) async {
    final data = await _apiClient.get(
      '/teacher/classrooms/$classroomId/students/$studentId',
    ) as Map<String, dynamic>;
    return TeacherStudentDetail.fromJson(data);
  }

  Future<void> markAttendance({
    required int studentId,
    required int classroomId,
    required String date,
    required String status,
  }) async {
    await _apiClient.post('/teacher/attendance', {
      'student_id': studentId,
      'classroom_id': classroomId,
      'date': date,
      'status': status,
    });
  }

  Future<void> recordGrade({
    required int studentId,
    required int classroomId,
    required String assessmentTitle,
    required double score,
    required double maxScore,
  }) async {
    await _apiClient.post('/teacher/grades', {
      'student_id': studentId,
      'classroom_id': classroomId,
      'assessment_title': assessmentTitle.trim(),
      'score': score,
      'max_score': maxScore,
    });
  }

  // ---- Student ----
  Future<StudentOverview> getStudentOverview() async {
    final data = await _apiClient.get('/student/overview') as Map<String, dynamic>;
    return StudentOverview.fromJson(data);
  }
}