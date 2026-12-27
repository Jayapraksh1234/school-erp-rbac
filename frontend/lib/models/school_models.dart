class AdminStats {
  final int totalUsers;
  final int totalAdmins;
  final int totalTeachers;
  final int totalStudents;
  final int totalClassrooms;
  final int activeUsers;

  AdminStats({
    required this.totalUsers,
    required this.totalAdmins,
    required this.totalTeachers,
    required this.totalStudents,
    required this.totalClassrooms,
    required this.activeUsers,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    return AdminStats(
      totalUsers: json['total_users'] as int,
      totalAdmins: json['total_admins'] as int,
      totalTeachers: json['total_teachers'] as int,
      totalStudents: json['total_students'] as int,
      totalClassrooms: json['total_classrooms'] as int,
      activeUsers: json['active_users'] as int,
    );
  }
}

class TeacherStats {
  final int totalClasses;
  final int totalStudents;
  final double averageAttendancePercentage;
  final double averageGradePercentage;

  TeacherStats({
    required this.totalClasses,
    required this.totalStudents,
    required this.averageAttendancePercentage,
    required this.averageGradePercentage,
  });

  factory TeacherStats.fromJson(Map<String, dynamic> json) {
    return TeacherStats(
      totalClasses: json['total_classes'] as int,
      totalStudents: json['total_students'] as int,
      averageAttendancePercentage: (json['average_attendance_percentage'] as num).toDouble(),
      averageGradePercentage: (json['average_grade_percentage'] as num).toDouble(),
    );
  }
}

class ClassroomModel {
  final int id;
  final String name;
  final String subject;
  final String academicYear;
  final int teacherId;
  final String teacherName;
  final int studentCount;

  ClassroomModel({
    required this.id,
    required this.name,
    required this.subject,
    required this.academicYear,
    required this.teacherId,
    required this.teacherName,
    required this.studentCount,
  });

  factory ClassroomModel.fromJson(Map<String, dynamic> json) {
    return ClassroomModel(
      id: json['id'] as int,
      name: json['name'] as String,
      subject: json['subject'] as String,
      academicYear: json['academic_year'] as String,
      teacherId: json['teacher_id'] as int,
      teacherName: json['teacher_name'] as String,
      studentCount: json['student_count'] as int,
    );
  }
}

class StudentRosterItem {
  final int id;
  final String fullName;
  final String email;
  final double attendancePercentage;
  final int totalAttendanceDays;
  final int presentDays;
  final double averageGradePercentage;
  final int gradesCount;

  StudentRosterItem({
    required this.id,
    required this.fullName,
    required this.email,
    this.attendancePercentage = 0.0,
    this.totalAttendanceDays = 0,
    this.presentDays = 0,
    this.averageGradePercentage = 0.0,
    this.gradesCount = 0,
  });

  factory StudentRosterItem.fromJson(Map<String, dynamic> json) {
    return StudentRosterItem(
      id: json['id'] as int,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      attendancePercentage: (json['attendance_percentage'] as num?)?.toDouble() ?? 0.0,
      totalAttendanceDays: (json['total_attendance_days'] as int?) ?? 0,
      presentDays: (json['present_days'] as int?) ?? 0,
      averageGradePercentage: (json['average_grade_percentage'] as num?)?.toDouble() ?? 0.0,
      gradesCount: (json['grades_count'] as int?) ?? 0,
    );
  }
}

class AttendanceItem {
  final String classroomName;
  final String subject;
  final String date;
  final String status;

  AttendanceItem({
    required this.classroomName,
    required this.subject,
    required this.date,
    required this.status,
  });

  factory AttendanceItem.fromJson(Map<String, dynamic> json) {
    return AttendanceItem(
      classroomName: json['classroom_name'] as String,
      subject: json['subject'] as String,
      date: json['date'] as String,
      status: json['status'] as String,
    );
  }
}

class GradeItem {
  final String classroomName;
  final String subject;
  final String assessmentTitle;
  final double score;
  final double maxScore;
  final double percentage;

  GradeItem({
    required this.classroomName,
    required this.subject,
    required this.assessmentTitle,
    required this.score,
    required this.maxScore,
    required this.percentage,
  });

  factory GradeItem.fromJson(Map<String, dynamic> json) {
    return GradeItem(
      classroomName: json['classroom_name'] as String,
      subject: json['subject'] as String,
      assessmentTitle: json['assessment_title'] as String,
      score: (json['score'] as num).toDouble(),
      maxScore: (json['max_score'] as num).toDouble(),
      percentage: (json['percentage'] as num).toDouble(),
    );
  }
}

class TeacherStudentDetail {
  final int id;
  final String fullName;
  final String email;
  final String classroomName;
  final String subject;
  final double attendancePercentage;
  final int totalAttendanceDays;
  final int presentDays;
  final int absentDays;
  final int lateDays;
  final double averageGradePercentage;
  final List<AttendanceItem> attendanceHistory;
  final List<GradeItem> grades;

  TeacherStudentDetail({
    required this.id,
    required this.fullName,
    required this.email,
    required this.classroomName,
    required this.subject,
    required this.attendancePercentage,
    required this.totalAttendanceDays,
    required this.presentDays,
    required this.absentDays,
    required this.lateDays,
    required this.averageGradePercentage,
    required this.attendanceHistory,
    required this.grades,
  });

  factory TeacherStudentDetail.fromJson(Map<String, dynamic> json) {
    return TeacherStudentDetail(
      id: json['id'] as int,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      classroomName: json['classroom_name'] as String,
      subject: json['subject'] as String,
      attendancePercentage: (json['attendance_percentage'] as num).toDouble(),
      totalAttendanceDays: json['total_attendance_days'] as int,
      presentDays: json['present_days'] as int,
      absentDays: json['absent_days'] as int,
      lateDays: json['late_days'] as int,
      averageGradePercentage: (json['average_grade_percentage'] as num).toDouble(),
      attendanceHistory: (json['attendance_history'] as List)
          .map((e) => AttendanceItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      grades: (json['grades'] as List)
          .map((e) => GradeItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class StudentOverview {
  final String fullName;
  final String email;
  final double attendancePercentage;
  final double averageGradePercentage;
  final List<ClassroomModel> classes;
  final List<AttendanceItem> attendance;
  final List<GradeItem> grades;

  StudentOverview({
    required this.fullName,
    required this.email,
    required this.attendancePercentage,
    required this.averageGradePercentage,
    required this.classes,
    required this.attendance,
    required this.grades,
  });

  factory StudentOverview.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>;
    return StudentOverview(
      fullName: profile['full_name'] as String,
      email: profile['email'] as String,
      attendancePercentage: (json['attendance_percentage'] as num).toDouble(),
      averageGradePercentage: (json['average_grade_percentage'] as num).toDouble(),
      classes: (json['enrolled_classes'] as List)
          .map((e) => ClassroomModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      attendance: (json['recent_attendance'] as List)
          .map((e) => AttendanceItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      grades: (json['recent_grades'] as List)
          .map((e) => GradeItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}