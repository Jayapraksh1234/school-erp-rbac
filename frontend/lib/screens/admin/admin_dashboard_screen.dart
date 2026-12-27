import 'package:flutter/material.dart';

import '../../models/school_models.dart';
import '../../models/user_model.dart';
import '../../services/erp_service.dart';
import '../../widgets/dashboard_shell.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/state_views.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final ErpService _erp = ErpService();
  AdminStats? _stats;
  List<UserModel> _users = [];
  List<ClassroomModel> _classrooms = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _erp.getAdminStats(),
        _erp.getUsers(),
        _erp.getAdminClassrooms(),
      ]);
      setState(() {
        _stats = results[0] as AdminStats;
        _users = results[1] as List<UserModel>;
        _classrooms = results[2] as List<ClassroomModel>;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _showCreateUserDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String selectedRole = 'student';

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create User Account'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) =>
                      (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (min 8 chars)'),
                  validator: (v) => (v == null || v.length < 8) ? 'Min 8 characters' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'student', child: Text('Student')),
                    DropdownMenuItem(value: 'teacher', child: Text('Teacher')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) => selectedRole = v ?? 'student',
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
                await _erp.createUser(
                  email: emailCtrl.text,
                  fullName: nameCtrl.text,
                  password: passCtrl.text,
                  role: selectedRole,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (created == true) _loadData();
  }

  Future<void> _toggleStatus(UserModel user) async {
    try {
      await _erp.toggleUserStatus(user.id, !user.isActive);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      title: 'Admin Dashboard',
      subtitle: 'Manage users, roles, classes, and system health',
      roleIcon: Icons.admin_panel_settings,
      actions: [
        ElevatedButton.icon(
          onPressed: _showCreateUserDialog,
          icon: const Icon(Icons.person_add_alt_1, size: 18),
          label: const Text('New User'),
        ),
      ],
      body: _loading
          ? const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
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
                              label: 'Total Users',
                              value: '${_stats!.totalUsers}',
                              icon: Icons.people_outline,
                              color: const Color(0xFF1E3A8A),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: StatCard(
                              label: 'Teachers',
                              value: '${_stats!.totalTeachers}',
                              icon: Icons.menu_book_outlined,
                              color: const Color(0xFF0D9488),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: StatCard(
                              label: 'Students',
                              value: '${_stats!.totalStudents}',
                              icon: Icons.school_outlined,
                              color: const Color(0xFF7C3AED),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: StatCard(
                              label: 'Classrooms',
                              value: '${_stats!.totalClassrooms}',
                              icon: Icons.class_outlined,
                              color: const Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 28),
                    const Text(
                      'User Management',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Name')),
                            DataColumn(label: Text('Email')),
                            DataColumn(label: Text('Role')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Action')),
                          ],
                          rows: _users
                              .map(
                                (u) => DataRow(
                                  cells: [
                                    DataCell(Text(u.fullName)),
                                    DataCell(Text(u.email)),
                                    DataCell(Chip(label: Text(u.role.displayName))),
                                    DataCell(
                                      Text(
                                        u.isActive ? 'Active' : 'Inactive',
                                        style: TextStyle(
                                          color: u.isActive ? Colors.green.shade700 : Colors.red.shade700,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      TextButton(
                                        onPressed: () => _toggleStatus(u),
                                        child: Text(u.isActive ? 'Deactivate' : 'Activate'),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Classrooms',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _classrooms.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final c = _classrooms[index];
                          return ListTile(
                            leading: const Icon(Icons.class_outlined, color: Color(0xFF1E3A8A)),
                            title: Text('${c.name} — ${c.subject}'),
                            subtitle: Text('Teacher: ${c.teacherName} • ${c.academicYear}'),
                            trailing: Chip(label: Text('${c.studentCount} students')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
