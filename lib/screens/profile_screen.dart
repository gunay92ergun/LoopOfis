import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final profile = appState.currentProfile;
    final company = appState.currentCompany;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 10),
            
            // User Avatar Banner
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 46,
                    backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                    child: Text(
                      profile != null && (profile.name.isNotEmpty || profile.surname.isNotEmpty)
                          ? "${profile.name.isNotEmpty ? profile.name[0] : ''}${profile.surname.isNotEmpty ? profile.surname[0] : ''}".toUpperCase()
                          : "LO",
                      style: TextStyle(
                        fontSize: 28, 
                        fontWeight: FontWeight.bold, 
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    profile?.fullname ?? 'Yükleniyor...',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile?.role == 'admin' ? 'Şirket Yöneticisi' : 'Şirket Çalışanı',
                    style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),

            // Profile details card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Kişisel Bilgiler',
                          style: theme.textTheme.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        TextButton.icon(
                          onPressed: () => _openEditProfileSheet(context, appState),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Düzenle', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _buildProfileRow(Icons.person_outline, 'Ad', profile?.name ?? ''),
                    _buildProfileRow(Icons.person_outline, 'Soyad', profile?.surname ?? ''),
                    _buildProfileRow(Icons.phone_android_outlined, 'Telefon', profile?.phone ?? ''),
                    _buildProfileRow(
                      Icons.calendar_today_outlined, 
                      'Katılım Tarihi', 
                      profile != null 
                          ? "${profile.joinedDate.day}.${profile.joinedDate.month}.${profile.joinedDate.year}"
                          : '',
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),

            // Company details card
            if (company != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Şirket Bilgileri',
                            style: theme.textTheme.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          if (profile?.role == 'admin')
                            TextButton.icon(
                              onPressed: () => _openEditCompanySheet(context, appState),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Düzenle', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                        ],
                      ),
                      const Divider(height: 24),
                      _buildProfileRow(Icons.business_outlined, 'Şirket Adı', company.name),
                      _buildProfileRow(Icons.description_outlined, 'Vergi Dairesi', company.taxOffice ?? '-'),
                      _buildProfileRow(Icons.numbers_outlined, 'Vergi Numarası', company.taxNo ?? '-'),
                      _buildProfileRow(Icons.location_on_outlined, 'Adres', company.address ?? '-'),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 32),

            // Logout button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent, width: 1.5),
              ).buildElevatedButton(
                onPressed: () async {
                  await appState.signOut();
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout_rounded),
                    SizedBox(width: 8),
                    Text('Oturumu Kapat'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openEditCompanySheet(BuildContext context, AppState appState) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditCompanySheet(appState: appState),
    );
  }

  void _openEditProfileSheet(BuildContext context, AppState appState) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditProfileSheet(appState: appState),
    );
  }
}

class _EditCompanySheet extends StatefulWidget {
  final AppState appState;
  const _EditCompanySheet({required this.appState});

  @override
  State<_EditCompanySheet> createState() => _EditCompanySheetState();
}

class _EditCompanySheetState extends State<_EditCompanySheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _taxNoController;
  late TextEditingController _taxOfficeController;
  late TextEditingController _addressController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final company = widget.appState.currentCompany;
    _nameController = TextEditingController(text: company?.name ?? '');
    _taxNoController = TextEditingController(text: company?.taxNo ?? '');
    _taxOfficeController = TextEditingController(text: company?.taxOffice ?? '');
    _addressController = TextEditingController(text: company?.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taxNoController.dispose();
    _taxOfficeController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          child: SingleChildScrollView(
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
                  'Firma Profilini Düzenle',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Firma Adı',
                    prefixIcon: Icon(Icons.business_outlined),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Firma adı boş bırakılamaz' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _taxOfficeController,
                  decoration: const InputDecoration(
                    labelText: 'Vergi Dairesi',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _taxNoController,
                  decoration: const InputDecoration(
                    labelText: 'Vergi Numarası',
                    prefixIcon: Icon(Icons.numbers_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  decoration: const InputDecoration(
                    labelText: 'Adres',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting 
                        ? null 
                        : () async {
                            if (!_formKey.currentState!.validate()) return;
                            setState(() {
                              _isSubmitting = true;
                            });

                            final error = await widget.appState.updateCompanyDetails(
                              name: _nameController.text.trim(),
                              taxNo: _taxNoController.text.trim(),
                              taxOffice: _taxOfficeController.text.trim(),
                              address: _addressController.text.trim(),
                            );

                            setState(() {
                              _isSubmitting = false;
                            });

                            if (mounted) {
                              Navigator.pop(context);
                              if (error == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Firma profili başarıyla güncellendi!'),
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
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final AppState appState;
  const _EditProfileSheet({required this.appState});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _surnameController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.appState.currentProfile;
    _nameController = TextEditingController(text: profile?.name ?? '');
    _surnameController = TextEditingController(text: profile?.surname ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          child: SingleChildScrollView(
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
                  'Profil Bilgilerini Düzenle',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Ad',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Ad boş bırakılamaz' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _surnameController,
                  decoration: const InputDecoration(
                    labelText: 'Soyad',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Soyad boş bırakılamaz' : null,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting 
                        ? null 
                        : () async {
                            if (!_formKey.currentState!.validate()) return;
                            setState(() {
                              _isSubmitting = true;
                            });

                            final error = await widget.appState.updateProfileDetails(
                              name: _nameController.text.trim(),
                              surname: _surnameController.text.trim(),
                            );

                            setState(() {
                              _isSubmitting = false;
                            });

                            if (mounted) {
                              Navigator.pop(context);
                              if (error == null) {
                                ScaffoldMessenger.of(context).showSnackBar( 
                                  const SnackBar(
                                    content: Text('Profil bilgileriniz başarıyla güncellendi!'),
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
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          ) 
                        : const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Extension to allow custom builders on buttons
extension CustomButtonBuilder on ButtonStyle {
  Widget buildElevatedButton({required VoidCallback? onPressed, required Widget child}) {
    return OutlinedButton(
      style: this,
      onPressed: onPressed,
      child: child,
    );
  }
}
