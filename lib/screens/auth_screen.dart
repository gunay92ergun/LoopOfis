import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  
  // Input Controllers
  final TextEditingController _fullnameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController(text: '5377071818');
  final TextEditingController _companyNameController = TextEditingController();
  final TextEditingController _taxNoController = TextEditingController();
  final TextEditingController _taxOfficeController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _fullnameController.dispose();
    _phoneController.dispose();
    _companyNameController.dispose();
    _taxNoController.dispose();
    _taxOfficeController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // --- OTP Verification Dialog ---
  Future<bool?> _showOtpDialog(String expectedCode, String phone) {
    final theme = Theme.of(context);
    final pinController = TextEditingController();

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [theme.colorScheme.primary, theme.colorScheme.tertiary],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.sms_outlined, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 12),
            const Text('SMS Doğrulama', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '+90 $phone numarasına gönderilen 6 haneli kodu girin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface.withOpacity(0.6)),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              autofocus: true,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 8),
              decoration: InputDecoration(
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                hintText: '••••••',
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              if (pinController.text.trim() == expectedCode) {
                Navigator.pop(context, true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Hatalı kod. Tekrar deneyin.'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            },
            child: const Text('Doğrula'),
          ),
        ],
      ),
    );
  }

  // --- Submit handler ---
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final appState = Provider.of<AppState>(context, listen: false);
    final phone = _phoneController.text.trim();

    try {
      // Validate phone number status in DB before triggering SMS
      final validationError = await appState.validatePhoneForAuth(
        phone: phone,
        isLogin: _isLogin,
      );
      if (validationError != null) {
        throw Exception(validationError);
      }

      // 1. Send SMS OTP code
      final otpCode = await appState.sendOtp(phone);
      if (otpCode == null) {
        throw Exception("SMS gönderilemedi. Lütfen telefon numaranızı kontrol edin.");
      }

      setState(() => _isLoading = false);

      // 2. Prompt user for OTP input
      if (!mounted) return;
      final isVerified = await _showOtpDialog(otpCode, phone);
      if (isVerified != true) return;

      setState(() => _isLoading = true);

      // 3. Complete authentication
      String? errorMessage;
      if (_isLogin) {
        errorMessage = await appState.loginOrClaimUser(phone: phone);
      } else {
        // Name & Surname split
        final parts = _fullnameController.text.trim().split(' ');
        final name = parts.isNotEmpty ? parts.first : '';
        final surname = parts.length > 1 ? parts.sublist(1).join(' ') : '';

        errorMessage = await appState.registerAdminAndCompany(
          name: name,
          surname: surname,
          phone: phone,
          companyName: _companyNameController.text.trim(),
          taxNo: _taxNoController.text.trim(),
          taxOffice: _taxOfficeController.text.trim(),
          address: _addressController.text.trim(),
        );
      }

      if (errorMessage != null) {
        throw Exception(errorMessage);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_isLogin ? 'Başarıyla giriş yapıldı!' : 'Şirket kaydı başarıyla oluşturuldu!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Stack(
        children: [
          // ── Gradient arka plan (Mavi tonları) ─────────────────
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF003A6B), // blueDarkest
                  Color(0xFF1B5886), // blueDark
                  Color(0xFF3776A1), // blueMedium
                ],
                stops: [0.0, 0.5, 1.0],
              ),
            ),
          ),

          // ── Parlayan dekoratif daireler ─────────────────────
          Positioned(
            top: -100,
            right: -50,
            child: _GlowCircle(size: 300, opacity: 0.15),
          ).animate().fade(duration: 800.ms),
          Positioned(
            bottom: -80,
            left: -100,
            child: _GlowCircle(size: 350, opacity: 0.1),
          ).animate().fade(duration: 1000.ms),

          // ── Ana içerik paneli ─────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 20),

                    // ── Logo animasyonu ────────────────────────
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: const Color(0xFF003A6B),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.25),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    )
                        .animate(onPlay: (controller) => controller.repeat(reverse: true))
                        .scale(begin: const Offset(0.95, 0.95), end: const Offset(1.05, 1.05), duration: 2.seconds, curve: Curves.easeInOut)
                        .moveY(begin: -5, end: 5, duration: 2.seconds, curve: Curves.easeInOut),

                    const SizedBox(height: 20),

                    // ── Başlık ──────────────────────────────
                    const Text(
                      'LoopOfis',
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.2,
                      ),
                    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.2, end: 0),

                    const SizedBox(height: 6),
                    Text(
                      _isLogin ? 'Kurumunuza bağlanın' : 'Yeni şirket kaydı oluşturun',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 30),

                    // ── Form Kartı ──────────────────────────
                    Container(
                      constraints: const BoxConstraints(maxWidth: 480),
                      decoration: BoxDecoration(
                        color: theme.brightness == Brightness.dark
                            ? theme.colorScheme.surface
                            : Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 40,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Giriş / Kayıt Seçici Tab
                            _TabSelector(
                              isLogin: _isLogin,
                              onChanged: (val) => setState(() => _isLogin = val),
                            ),
                            const SizedBox(height: 24),

                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              child: Column(
                                children: [
                                  if (!_isLogin) ...[
                                    _buildField(
                                      controller: _fullnameController,
                                      label: 'Ad Soyad',
                                      icon: Icons.person_outline,
                                      validator: (val) => val == null || val.trim().isEmpty ? 'Ad Soyad giriniz' : null,
                                    ),
                                    const SizedBox(height: 14),
                                    _buildField(
                                      controller: _companyNameController,
                                      label: 'Şirket Adı',
                                      icon: Icons.business_outlined,
                                      validator: (val) => val == null || val.trim().isEmpty ? 'Şirket adı giriniz' : null,
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildField(
                                            controller: _taxOfficeController,
                                            label: 'Vergi Dairesi',
                                            icon: Icons.gavel_outlined,
                                            validator: (val) => val == null || val.trim().isEmpty ? 'Vergi dairesi giriniz' : null,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _buildField(
                                            controller: _taxNoController,
                                            label: 'Vergi No',
                                            icon: Icons.numbers_outlined,
                                            inputType: TextInputType.number,
                                            validator: (val) => val == null || val.trim().isEmpty ? 'Vergi no giriniz' : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    _buildField(
                                      controller: _addressController,
                                      label: 'Şirket Adresi',
                                      icon: Icons.location_on_outlined,
                                      validator: (val) => val == null || val.trim().isEmpty ? 'Adres giriniz' : null,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  _buildField(
                                    controller: _phoneController,
                                    label: 'Telefon Numarası',
                                    hint: '5xx xxx xx xx',
                                    prefix: '+90 ',
                                    icon: Icons.phone_android_outlined,
                                    inputType: TextInputType.phone,
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) return 'Telefon giriniz';
                                      final clean = val.replaceAll(RegExp(r'\D'), '');
                                      if (clean.length != 10) return '10 haneli telefon numarası girin';
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            // Gönder / Onayla Butonu
                            SizedBox(
                              height: 54,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.colorScheme.primary,
                                  foregroundColor: theme.brightness == Brightness.dark 
                                      ? const Color(0xFF003A6B) 
                                      : Colors.white,
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : Text(_isLogin ? 'Kod Gönder ve Giriş Yap' : 'Şirketi Kur ve Onayla'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(delay: 150.ms, duration: 600.ms).slideY(begin: 0.1, end: 0),

                    const SizedBox(height: 24),
                    Text(
                      'LoopOfis · Kurumsal İletişim ve Proje Yönetimi',
                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    String? prefix,
    TextInputType inputType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      keyboardType: inputType,
      style: TextStyle(
        color: isDark ? Colors.white : Colors.black87,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefix,
        prefixIcon: Icon(icon, color: isDark ? const Color(0xFF89CFF1).withOpacity(0.7) : const Color(0xFF1B5886)),
      ),
      validator: validator,
    );
  }
}

// ─── Glow Circle Decoration ───
class _GlowCircle extends StatelessWidget {
  final double size;
  final double opacity;

  const _GlowCircle({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(opacity),
      ),
    );
  }
}

// ─── Custom Sliding Tab Selector ───
class _TabSelector extends StatelessWidget {
  final bool isLogin;
  final ValueChanged<bool> onChanged;

  const _TabSelector({
    required this.isLogin,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            alignment: isLogin ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withOpacity(0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(true),
                  behavior: HitTestBehavior.opaque,
                  child: Center(
                    child: Text(
                      'Giriş Yap',
                      style: TextStyle(
                        color: isLogin
                            ? (isDark ? const Color(0xFF003A6B) : Colors.white)
                            : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(false),
                  behavior: HitTestBehavior.opaque,
                  child: Center(
                    child: Text(
                      'Şirket Kaydet',
                      style: TextStyle(
                        color: !isLogin
                            ? (isDark ? const Color(0xFF003A6B) : Colors.white)
                            : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
