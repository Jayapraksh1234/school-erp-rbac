import 'package:flutter/material.dart';

import '../../models/school_models.dart';
import '../../services/erp_service.dart';
import '../../widgets/dashboard_shell.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/state_views.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final ErpService _erp = ErpService();
  StudentOverview? _overview;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _erp.getStudentOverview();
      setState(() {
        _overview = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;

    return DashboardShell(
      title: 'Student Dashboard',
      subtitle: 'Your profile, enrolled classes, attendance, and academic performance',
      roleIcon: Icons.school,
      body: _loading
          ? const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
          : _error != null || overview == null
              ? ErrorStateView(message: _error ?? 'Could not load profile.', onRetry: _loadOverview)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: 240,
                          child: StatCard(
                            label: 'Attendance Rate',
                            value: '${overview.attendancePercentage.toStringAsFixed(1)}%',
                            icon: Icons.event_available,
                            color: const Color(0xFF0D9488),
                          ),
                        ),
                        SizedBox(
                          width: 240,
                          child: StatCard(
                            label: 'Average Grade',
                            value: '${overview.averageGradePercentage.toStringAsFixed(1)}%',
                            icon: Icons.grading,
                            color: const Color(0xFF1E3A8A),
                          ),
                        ),
                        SizedBox(
                          width: 240,
                          child: StatCard(
                            label: 'Enrolled Classes',
                            value: '${overview.classes.length}',
                            icon: Icons.class_outlined,
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'My Grades',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: overview.grades.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: Text('No grades recorded yet.'),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: overview.grades.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final g = overview.grades[index];
                                return ListTile(
                                  title: Text('${g.assessmentTitle} (${g.subject})'),
                                  subtitle: Text(g.classroomName),
                                  trailing: Text(
                                    '${g.score.toStringAsFixed(1)} / ${g.maxScore.toStringAsFixed(1)} (${g.percentage.toStringAsFixed(1)}%)',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Recent Attendance',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: overview.attendance.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: Text('No attendance records yet.'),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: overview.attendance.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final a = overview.attendance[index];
                                final isPresent = a.status == 'present';
                                return ListTile(
                                  title: Text('${a.subject} — ${a.classroomName}'),
                                  subtitle: Text(a.date),
                                  trailing: Chip(
                                    label: Text(a.status.toUpperCase()),
                                    backgroundColor: isPresent
                                        ? Colors.green.shade50
                                        : a.status == 'late'
                                            ? Colors.orange.shade50
                                            : Colors.red.shade50,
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
