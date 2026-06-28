import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import 'chat_detail_screen.dart';

class EmployeeManagementScreen extends StatefulWidget {
  const EmployeeManagementScreen({super.key});

  @override
  State<EmployeeManagementScreen> createState() => _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _openInviteSheet() {
    final theme = Theme.of(context);
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark 
                      ? const Color(0xFF172832) 
                      : Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.brightness == Brightness.dark 
                                ? Colors.white24 
                                : Colors.black12,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Yeni Çalışan Davet Et',
                        style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Çalışan kaydolduğunda otomatik olarak gruba katılacaktır.',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Ad',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Ad giriniz' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _surnameController,
                        decoration: const InputDecoration(
                          labelText: 'Soyad',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Soyad giriniz' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Telefon Numarası',
                          hintText: '5xx xxx xx xx',
                          prefixIcon: Icon(Icons.phone_android_outlined),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Telefon giriniz';
                          final clean = val.replaceAll(RegExp(r'\D'), '');
                          if (clean.length != 10) return '10 haneli telefon numarası girin';
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isSubmitting 
                              ? null 
                              : () async {
                                  if (!_formKey.currentState!.validate()) return;
                                  setModalState(() => _isSubmitting = true);
                                  
                                  final appState = Provider.of<AppState>(context, listen: false);
                                  final error = await appState.inviteEmployee(
                                    name: _nameController.text.trim(),
                                    surname: _surnameController.text.trim(),
                                    phone: _phoneController.text.trim(),
                                  );

                                  setModalState(() => _isSubmitting = false);
                                  
                                  if (mounted) {
                                    Navigator.pop(context);
                                    if (error == null) {
                                      _nameController.clear();
                                      _surnameController.clear();
                                      _phoneController.clear();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Çalışan başarıyla davet edildi!'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(error),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                    }
                                  }
                                },
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Text('Çalışanı Kaydet'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final theme = Theme.of(context);
    final isAdmin = appState.currentProfile?.role == 'admin';

    final employees = appState.employees;
    final invites = isAdmin ? appState.pendingInvites : [];
    final totalCount = employees.length + invites.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Çalışan Yönetimi' : 'Çalışanlar'),
        actions: [
          IconButton(
            onPressed: () => appState.loadEmployees(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: totalCount == 0
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.people_outline, size: 64, color: theme.colorScheme.primary.withOpacity(0.4)),
                  const SizedBox(height: 16),
                  const Text('Henüz çalışan eklenmemiş.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Sağ alttaki butondan çalışan davet edin.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ).animate().fadeIn(duration: 500.ms),
            )
          : RefreshIndicator(
              onRefresh: () => appState.loadEmployees(),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: totalCount,
                itemBuilder: (context, index) {
                  if (index < employees.length) {
                    final employee = employees[index];
                    final isOwner = employee.id == appState.currentCompany?.ownerId;
                    final unreadCount = appState.unreadDmCountsPerSender[employee.id] ?? 0;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 0.5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: theme.colorScheme.primary.withOpacity(0.08),
                          width: 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          if (employee.id == appState.currentProfile?.id) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kendinizle mesajlaşamazsınız.')),
                            );
                            return;
                          }
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatDetailScreen(
                                projectId: null,
                                receiverId: employee.id,
                                projectTitle: employee.fullname,
                              ),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            // Custom Employee Avatar with Gradient
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  colors: isOwner
                                      ? [Colors.amber.shade400, Colors.amber.shade700]
                                      : [theme.colorScheme.primary.withOpacity(0.8), theme.colorScheme.primary],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isOwner ? Colors.amber : theme.colorScheme.primary)
                                        .withOpacity(0.12),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  (employee.name.isNotEmpty || employee.surname.isNotEmpty)
                                      ? "${employee.name.isNotEmpty ? employee.name[0] : ''}${employee.surname.isNotEmpty ? employee.surname[0] : ''}".toUpperCase()
                                      : "LO",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            
                            // Employee Information
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    employee.fullname,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.phone_android_rounded,
                                        size: 13,
                                        color: theme.colorScheme.onSurface.withOpacity(0.4),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        employee.phone,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface.withOpacity(0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (unreadCount > 0) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            
                            // Employee Role Badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isOwner
                                    ? Colors.amber.shade50
                                    : theme.colorScheme.primary.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isOwner
                                      ? Colors.amber.shade200
                                      : theme.colorScheme.primary.withOpacity(0.15),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isOwner) ...[
                                    Icon(Icons.shield_outlined, size: 12, color: Colors.amber.shade800),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    isOwner ? 'Yönetici' : 'Çalışan',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isOwner
                                          ? Colors.amber.shade800
                                          : theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      ),
                    ).animate().fadeIn(delay: (50 * index).ms).slideY(begin: 0.05, end: 0);
                  } else {
                    // Pending Invite card
                    final invite = invites[index - employees.length];
                    final inviteName = invite['name'] ?? '';
                    final inviteSurname = invite['surname'] ?? '';
                    final invitePhone = invite['phone'] ?? '';
                    final inviteId = invite['id'].toString();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 0.5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: Colors.orange.withOpacity(0.15),
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            // Pending Invite Icon with Orange Gradient
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  colors: [Colors.orange.shade400, Colors.deepOrange.shade600],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.orange.withOpacity(0.12),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  (inviteName.isNotEmpty || inviteSurname.isNotEmpty)
                                      ? "${inviteName.isNotEmpty ? inviteName[0] : ''}${inviteSurname.isNotEmpty ? inviteSurname[0] : ''}".toUpperCase()
                                      : "LO",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            
                            // Invite Information
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "$inviteName $inviteSurname",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.phone_android_rounded,
                                        size: 13,
                                        color: theme.colorScheme.onSurface.withOpacity(0.4),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        invitePhone,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface.withOpacity(0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            
                            // Cancel Invite and Badge
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.orange.shade200,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    'Davet Edildi',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange.shade800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                TextButton(
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Daveti İptal Et'),
                                        content: const Text('Bu çalışanın gruba katılma davetiyesini iptal etmek istiyor musunuz?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context, false),
                                            child: const Text('Vazgeç'),
                                          ),
                                          TextButton(
                                            onPressed: () => Navigator.pop(context, true),
                                            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                                            child: const Text('İptal Et'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await appState.cancelInvite(inviteId);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Davetiye iptal edildi.')),
                                        );
                                      }
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(40, 20),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: Colors.red.shade400,
                                  ),
                                  child: const Text(
                                    'İptal Et',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(delay: (50 * index).ms).slideY(begin: 0.05, end: 0);
                  }
                },
              ),
            ),
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              onPressed: _openInviteSheet,
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.brightness == Brightness.dark ? const Color(0xFF003A6B) : Colors.white,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
