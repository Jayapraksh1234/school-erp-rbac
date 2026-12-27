import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/school_models.dart';
import '../../services/erp_service.dart';
import '../../widgets/dashboard_shell.dart';
import '../../widgets/state_views.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final ErpService _erp = ErpService();
  List<ClassroomModel> _classrooms = [];
  ClassroomModel? _selectedClass;
  List<StudentRosterItem> _students = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final classes = await _erp.getTeacherClassrooms();
      ClassroomModel? initial = classes.isNotEmpty ? classes.first : null;
      List<StudentRosterItem> roster = [];
      if (initial != null) {
        roster = await _erp.getClassroomStudents(initial.id);
      }
      setState(() {
        _classrooms = classes;
        _selectedClass = initial;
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

    await showDialog<void>(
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Grade recorded for ${student.fullName}.')),
                  );
                }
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
  }

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      title: 'Teacher Dashboard',
      subtitle: 'Manage your assigned classes, attendance, and grades',
      roleIcon: Icons.menu_book,
      body: _loading
          ? const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadClasses)
              : _classrooms.isEmpty
                  ? const Center(child: Text('No classes assigned to you yet.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _classrooms.map((c) {
                            final selected = _selectedClass?.id == c.id;
                            return ChoiceChip(
                              label: Text('${c.name} — ${c.subject}'),
                              selected: selected,
                              onSelected: (_) => _selectClass(c),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Enrolled Students (${_students.length})',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _students.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final s = _students[index];
                              return ListTile(
                                leading: CircleAvatar(
                                  child: Text(s.fullName.isNotEmpty ? s.fullName[0] : '?'),
                                ),
                                title: Text(s.fullName),
                                subtitle: Text(s.email),
                                trailing: Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () => _markAttendance(s, 'present'),
                                      child: const Text('Present'),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => _markAttendance(s, 'absent'),
                                      child: const Text('Absent'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => _showAddGradeDialog(s),
                                      child: const Text('Add Grade'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
    );
  }
}
