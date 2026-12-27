import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/school_models.dart';
import '../../services/erp_service.dart';
import '../../widgets/dashboard_shell.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/state_views.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final ErpService _erp = ErpService();
  TeacherStats? _stats;
  List<ClassroomModel> _classrooms = [];
  ClassroomModel? _selectedClass;
  List<StudentRosterItem> _students = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard({int? keepClassId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _erp.getTeacherStats(),
        _erp.getTeacherClassrooms(),
      ]);
      final stats = results[0] as TeacherStats;
      final classes = results[1] as List<ClassroomModel>;

      ClassroomModel? target;
      if (classes.isNotEmpty) {
        target = classes.firstWhere(
          (c) => c.id == keepClassId,
          orElse: () => classes.first,
        );
      }

      List<StudentRosterItem> roster = [];
      if (target != null) {
        roster = await _erp.getClassroomStudents(target.id);
      }
      setState(() {
        _stats = stats;
        _classrooms = classes;
        _selectedClass = target;
        _students = roster;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectClass(ClassroomModel cls) async {
    setState(() {
      _selectedClass = cls;
      _loading = true;
    });
    try {
      final roster = await _erp.getClassroomStudents(cls.id);
      setState(() {
        _students = roster;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _markAttendance(StudentRosterItem student, String status) async {
    final cls = _selectedClass;
    if (cls == null) return;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    try {
      await _erp.markAttendance(
        studentId: student.id,
        classroomId: cls.id,
        date: today,
        status: status,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Marked ${student.fullName} as $status ($today).')),
        );
      }
      await _loadDashboard(keepClassId: cls.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showAddGradeDialog(StudentRosterItem student) async {
    final cls = _selectedClass;
    if (cls == null) return;
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final scoreCtrl = TextEditingController();
    final maxCtrl = TextEditingController(text: '100');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add Grade — ${student.fullName}'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Assessment Title'),
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: scoreCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Score'),
                  validator: (v) {
                    final parsed = double.tryParse(v ?? '');
                    if (parsed == null || parsed < 0) return 'Enter a valid score';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: maxCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Max Score'),
                  validator: (v) {
                    final parsed = double.tryParse(v ?? '');
                    if (parsed == null || parsed <= 0) return 'Must be > 0';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await _erp.recordGrade(
                  studentId: student.id,
                  classroomId: cls.id,
                  assessmentTitle: titleCtrl.text,
                  score: double.parse(scoreCtrl.text),
                  maxScore: double.parse(maxCtrl.text),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Save Grade'),
          ),
        ],
      ),
    );

    if (saved == true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Grade recorded for ${student.fullName}.')),
        );
      }
      await _loadDashboard(keepClassId: cls.id);
    }
  }

  Future<void> _showStudentDetails(StudentRosterItem student) async {
    final cls = _selectedClass;
    if (cls == null) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => FutureBuilder<TeacherStudentDetail>(
        future: _erp.getStudentDetail(cls.id, student.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AlertDialog(
              content: SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return AlertDialog(
              title: const Text('Student Details'),
              content: Text(snapshot.error?.toString() ?? 'Could not load details.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
              ],
            );
          }

          final d = snapshot.data!;
          return AlertDialog(
            title: Row(
              children: [
                CircleAvatar(child: Text(d.fullName.isNotEmpty ? d.fullName[0] : '?')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.fullName, style: const TextStyle(fontSize: 18)),
                      Text(
                        '${d.email} • ${d.classroomName} (${d.subject})',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _miniBadge('Attendance', '${d.attendancePercentage.toStringAsFixed(1)}%', const Color(0xFF0D9488)),
                        _miniBadge('Avg Grade', '${d.averageGradePercentage.toStringAsFixed(1)}%', const Color(0xFF1E3A8A)),
                        _miniBadge('Present', '${d.presentDays}', Colors.green.shade700),
                        _miniBadge('Late', '${d.lateDays}', Colors.orange.shade700),
                        _miniBadge('Absent', '${d.absentDays}', Colors.red.shade700),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text('Assessments & Grades', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    if (d.grades.isEmpty)
                      const Text('No grades recorded yet.', style: TextStyle(color: Color(0xFF64748B)))
                    else
                      ...d.grades.map(
                        (g) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(g.assessmentTitle),
                          trailing: Text(
                            '${g.score.toStringAsFixed(1)} / ${g.maxScore.toStringAsFixed(1)} (${g.percentage.toStringAsFixed(1)}%)',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Text('Attendance History', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    if (d.attendanceHistory.isEmpty)
                      const Text('No attendance marked yet.', style: TextStyle(color: Color(0xFF64748B)))
                    else
                      ...d.attendanceHistory.map(
                        (a) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(a.date),
                          trailing: Chip(
                            label: Text(a.status.toUpperCase(), style: const TextStyle(fontSize: 11)),
                            backgroundColor: a.status == 'present'
                                ? Colors.green.shade50
                                : a.status == 'late'
                                    ? Colors.orange.shade50
                                    : Colors.red.shade50,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          );
        },
      ),
    );
  }

  Widget _miniBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 15)),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
        ],
      ),
    );
  }

  Color _scoreColor(double pct) {
    if (pct >= 80) return Colors.green.shade700;
    if (pct >= 60) return Colors.orange.shade700;
    return Colors.red.shade700;
  }

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      title: 'Teacher Dashboard',
      subtitle: 'Track class performance, student details, attendance, and grades',
      roleIcon: Icons.menu_book,
      body: _loading
          ? const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadDashboard)
              : _classrooms.isEmpty
                  ? const Center(child: Text('No classes assigned to you yet.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_stats != null)
                          Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            children: [
                              SizedBox(
                                width: 220,
                                child: StatCard(
                                  label: 'Assigned Classes',
                                  value: '${_stats!.totalClasses}',
                                  icon: Icons.class_outlined,
                                  color: const Color(0xFF1E3A8A),
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: StatCard(
                                  label: 'Total Students',
                                  value: '${_stats!.totalStudents}',
                                  icon: Icons.people_outline,
                                  color: const Color(0xFF7C3AED),
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: StatCard(
                                  label: 'Avg Attendance',
                                  value: '${_stats!.averageAttendancePercentage.toStringAsFixed(1)}%',
                                  icon: Icons.event_available,
                                  color: const Color(0xFF0D9488),
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: StatCard(
                                  label: 'Avg Class Grade',
                                  value: '${_stats!.averageGradePercentage.toStringAsFixed(1)}%',
                                  icon: Icons.grading,
                                  color: const Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _classrooms.map((c) {
                            final selected = _selectedClass?.id == c.id;
                            return ChoiceChip(
                              label: Text('${c.name} — ${c.subject} (${c.studentCount})'),
                              selected: selected,
                              onSelected: (_) => _selectClass(c),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Student Performance Roster (${_students.length})',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Student')),
                                DataColumn(label: Text('Attendance')),
                                DataColumn(label: Text('Avg Grade')),
                                DataColumn(label: Text('Assessments')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: _students.map((s) {
                                return DataRow(
                                  cells: [
                                    DataCell(
                                      InkWell(
                                        onTap: () => _showStudentDetails(s),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.fullName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1E3A8A),
                                              ),
                                            ),
                                            Text(
                                              s.email,
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        s.totalAttendanceDays == 0
                                            ? '—'
                                            : '${s.attendancePercentage.toStringAsFixed(1)}% (${s.presentDays}/${s.totalAttendanceDays})',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: s.totalAttendanceDays == 0
                                              ? const Color(0xFF64748B)
                                              : _scoreColor(s.attendancePercentage),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        s.gradesCount == 0
                                            ? '—'
                                            : '${s.averageGradePercentage.toStringAsFixed(1)}%',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: s.gradesCount == 0
                                              ? const Color(0xFF64748B)
                                              : _scoreColor(s.averageGradePercentage),
                                        ),
                                      ),
                                    ),
                                    DataCell(Text('${s.gradesCount}')),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextButton(
                                            onPressed: () => _showStudentDetails(s),
                                            style: TextButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            ),
                                            child: const Text('Details'),
                                          ),
                                          const SizedBox(width: 6),
                                          OutlinedButton(
                                            onPressed: () => _markAttendance(s, 'present'),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            ),
                                            child: const Text('Present'),
                                          ),
                                          const SizedBox(width: 6),
                                          OutlinedButton(
                                            onPressed: () => _markAttendance(s, 'absent'),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            ),
                                            child: const Text('Absent'),
                                          ),
                                          const SizedBox(width: 6),
                                          ElevatedButton(
                                            onPressed: () => _showAddGradeDialog(s),
                                            style: ElevatedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            ),
                                            child: const Text('Add Grade'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}