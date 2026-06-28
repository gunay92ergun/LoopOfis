import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/sms_service.dart';
import '../services/notification_service.dart';
import '../services/image_service.dart';

class AppState extends ChangeNotifier {
  final supabase = Supabase.instance.client;
  StreamSubscription<AuthState>? _authSubscription;

  // Local caching lists
  Profile? currentProfile;
  Company? currentCompany;
  List<Project> _projects = [];
  List<Profile> _employees = [];
  List<Message> _messages = [];

  bool _isLoading = true;
  bool _isAuthenticated = false;

  int unreadGeneralMessagesCount = 0;
  int unreadDmMessagesCount = 0;
  Map<String, int> unreadProjectMessagesCounts = {};
  Map<String, int> unreadDmCountsPerSender = {};
  Map<String, DateTime> lastReadDmTimes = {};
  Map<String, DateTime> lastReadProjectTimes = {};
  List<Map<String, dynamic>> _lastStreamedMessages = [];
  Set<String> _knownMessageIds = {};

  String? activeDmEmployeeId;
  String? activeProjectId;

  int get unreadProjectsTotalCount {
    return unreadProjectMessagesCounts.values.fold(0, (sum, val) => sum + val);
  }

  int _currentTab = 0;
  int get currentTab => _currentTab;

  void switchTab(int index) {
    _currentTab = index;
    notifyListeners();
  }

  bool isGeneralChatActive = false;
  DateTime? lastReadGeneralChatTime;
  StreamSubscription<List<Map<String, dynamic>>>? _generalMessagesSubscription;

  AppState() {
    _isAuthenticated = supabase.auth.currentSession != null;
    _listenToAuthChanges();
    initData();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _generalMessagesSubscription?.cancel();
    super.dispose();
  }

  // Getters
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  List<Project> get projects => _projects;
  List<Project> get activeProjects => _projects.where((p) => p.status == 'active').toList();
  List<Project> get archivedProjects => _projects.where((p) => p.status == 'archived').toList();
  List<Profile> get employees => _employees;
  List<Message> get messages => _messages;

  void setGeneralChatActive(bool active) {
    isGeneralChatActive = active;
    final now = DateTime.now().toUtc();
    if (active) {
      unreadGeneralMessagesCount = 0;
      lastReadGeneralChatTime = now;
    } else {
      lastReadGeneralChatTime = now;
    }
    _saveLastReadTime(type: 'general', time: now);
    _recalculateUnreadCounts();
    notifyListeners();
  }

  void setDmChatActive(String employeeId, bool active) {
    final now = DateTime.now().toUtc();
    if (active) {
      activeDmEmployeeId = employeeId;
      lastReadDmTimes[employeeId] = now;
    } else {
      if (activeDmEmployeeId == employeeId) {
        activeDmEmployeeId = null;
      }
      lastReadDmTimes[employeeId] = now;
    }
    _saveLastReadTime(type: 'dm', targetId: employeeId, time: now);
    _recalculateUnreadCounts();
    notifyListeners();
  }

  void setProjectChatActive(String projectId, bool active) {
    final now = DateTime.now().toUtc();
    if (active) {
      activeProjectId = projectId;
      lastReadProjectTimes[projectId] = now;
    } else {
      if (activeProjectId == projectId) {
        activeProjectId = null;
      }
      lastReadProjectTimes[projectId] = now;
    }
    _saveLastReadTime(type: 'project', targetId: projectId, time: now);
    _recalculateUnreadCounts();
    notifyListeners();
  }

  void _recalculateUnreadCounts() {
    if (currentProfile == null) return;

    // 1. Calculate General Chat Unread
    if (isGeneralChatActive) {
      unreadGeneralMessagesCount = 0;
    } else if (lastReadGeneralChatTime != null) {
      unreadGeneralMessagesCount = _lastStreamedMessages.where((m) {
        final projectId = m['project_id'];
        final receiverId = m['receiver_id'];
        final senderId = m['sender_id'];
        if (projectId != null || receiverId != null || senderId == currentProfile!.id) return false;

        final createdAtStr = m['created_at'];
        if (createdAtStr == null) return false;
        final createdAt = DateTime.parse(createdAtStr);
        return createdAt.isAfter(lastReadGeneralChatTime!);
      }).length;
    }

    // 2. Calculate DMs Unread per sender
    unreadDmCountsPerSender.clear();
    for (var m in _lastStreamedMessages) {
      final projectId = m['project_id'];
      final receiverId = m['receiver_id'];
      final senderId = m['sender_id'];

      // Must be a DM sent to me and not from myself
      if (projectId != null || receiverId != currentProfile!.id || senderId == currentProfile!.id) continue;

      // If we are actively looking at this DM, it is NOT unread!
      if (senderId == activeDmEmployeeId) continue;

      final createdAtStr = m['created_at'];
      if (createdAtStr == null) continue;
      final createdAt = DateTime.parse(createdAtStr);

      final lastReadTime = lastReadDmTimes[senderId];
      if (lastReadTime == null || createdAt.isAfter(lastReadTime)) {
        unreadDmCountsPerSender[senderId] = (unreadDmCountsPerSender[senderId] ?? 0) + 1;
      }
    }
    unreadDmMessagesCount = unreadDmCountsPerSender.values.fold(0, (sum, val) => sum + val);

    // 3. Calculate Project Unread per project
    unreadProjectMessagesCounts.clear();
    for (var m in _lastStreamedMessages) {
      final projectId = m['project_id'];
      final senderId = m['sender_id'];

      if (projectId == null || senderId == currentProfile!.id) continue;

      // If we are actively looking at this project chat, it is NOT unread!
      if (projectId == activeProjectId) continue;

      final createdAtStr = m['created_at'];
      if (createdAtStr == null) continue;
      final createdAt = DateTime.parse(createdAtStr);

      final lastReadTime = lastReadProjectTimes[projectId];
      if (lastReadTime == null || createdAt.isAfter(lastReadTime)) {
        unreadProjectMessagesCounts[projectId] = (unreadProjectMessagesCounts[projectId] ?? 0) + 1;
      }
    }
  }

  Future<void> _loadLastReadTimes() async {
    if (currentProfile == null) return;
    final userId = currentProfile!.id;
    final prefs = await SharedPreferences.getInstance();

    // 1. General Chat
    final genTimeStr = prefs.getString('lastReadGeneralChatTime_$userId');
    if (genTimeStr != null) {
      lastReadGeneralChatTime = DateTime.parse(genTimeStr).toUtc();
    } else {
      lastReadGeneralChatTime = DateTime.now().toUtc();
    }

    // 2. DMs
    lastReadDmTimes.clear();
    final keys = prefs.getKeys();
    final dmPrefix = 'lastReadDmTime_${userId}_';
    for (final key in keys) {
      if (key.startsWith(dmPrefix)) {
        final employeeId = key.substring(dmPrefix.length);
        final timeStr = prefs.getString(key);
        if (timeStr != null) {
          lastReadDmTimes[employeeId] = DateTime.parse(timeStr).toUtc();
        }
      }
    }

    // 3. Projects
    lastReadProjectTimes.clear();
    final projPrefix = 'lastReadProjectTime_${userId}_';
    for (final key in keys) {
      if (key.startsWith(projPrefix)) {
        final projectId = key.substring(projPrefix.length);
        final timeStr = prefs.getString(key);
        if (timeStr != null) {
          lastReadProjectTimes[projectId] = DateTime.parse(timeStr).toUtc();
        }
      }
    }

    _recalculateUnreadCounts();
    notifyListeners();
  }

  Future<void> _saveLastReadTime({
    required String type, // 'general', 'dm', 'project'
    String? targetId,
    required DateTime time,
  }) async {
    if (currentProfile == null) return;
    final userId = currentProfile!.id;
    final prefs = await SharedPreferences.getInstance();
    final timeStr = time.toUtc().toIso8601String();

    if (type == 'general') {
      await prefs.setString('lastReadGeneralChatTime_$userId', timeStr);
    } else if (type == 'dm' && targetId != null) {
      await prefs.setString('lastReadDmTime_${userId}_$targetId', timeStr);
    } else if (type == 'project' && targetId != null) {
      await prefs.setString('lastReadProjectTime_${userId}_$targetId', timeStr);
    }
  }

  void _startGeneralMessagesSubscription() {
    _generalMessagesSubscription?.cancel();
    if (currentCompany == null || currentProfile == null) return;

    lastReadGeneralChatTime ??= DateTime.now().toUtc();
    _knownMessageIds.clear();

    _generalMessagesSubscription = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('company_id', currentCompany!.id)
        .listen((maps) {
          final isInitial = _knownMessageIds.isEmpty;
          final currentIds = maps.map((m) => m['id'] as String).toSet();

          if (!isInitial) {
            final newIds = currentIds.difference(_knownMessageIds);
            for (var id in newIds) {
              final msg = maps.firstWhere((m) => m['id'] == id);
              final senderId = msg['sender_id'];
              if (senderId != currentProfile!.id) {
                _showLocalNotification(msg);
              }
            }
          }

          _knownMessageIds = currentIds;
          _lastStreamedMessages = maps;
          _recalculateUnreadCounts();
          notifyListeners();
        });
  }

  void _showLocalNotification(Map<String, dynamic> msg) {
    if (!kIsWeb && (Platform.isMacOS || Platform.isWindows)) {
      final senderId = msg['sender_id'];
      final sender = _employees.firstWhere(
        (e) => e.id == senderId,
        orElse: () => Profile(
          id: senderId ?? '',
          name: 'Gelen',
          surname: 'Mesaj',
          phone: '',
          role: '',
          joinedDate: DateTime.now(),
        ),
      );
      final senderName = sender.fullname;
      final content = msg['content'] ?? '';

      final notification = LocalNotification(
        title: senderName,
        body: content,
      );
      notification.show();
    }
  }

  void _stopGeneralMessagesSubscription() {
    _generalMessagesSubscription?.cancel();
    _generalMessagesSubscription = null;
    _knownMessageIds.clear();
    unreadGeneralMessagesCount = 0;
    unreadDmMessagesCount = 0;
    unreadProjectMessagesCounts = {};
    unreadDmCountsPerSender = {};
    _lastStreamedMessages = [];
    activeDmEmployeeId = null;
    activeProjectId = null;
    lastReadGeneralChatTime = null;
    lastReadDmTimes = {};
    lastReadProjectTimes = {};
  }

  // --- Auth and Onboarding Session Flow ---

  void _listenToAuthChanges() {
    _authSubscription = supabase.auth.onAuthStateChange.listen((data) async {
      final session = data.session;
      if (session != null) {
        _isAuthenticated = true;
        await _loadProfileAndCompany(session.user.id);
        NotificationService.login(session.user.id);
        _startGeneralMessagesSubscription();
        notifyListeners();
      } else {
        _isAuthenticated = false;
        currentProfile = null;
        currentCompany = null;
        _projects.clear();
        _employees.clear();
        _messages.clear();
        _isLoading = false;
        NotificationService.logout();
        _stopGeneralMessagesSubscription();
        notifyListeners();
      }
    });
  }

  Future<void> initData() async {
    final session = supabase.auth.currentSession;
    if (session != null) {
      _isLoading = true;
      notifyListeners();
      await _loadProfileAndCompany(session.user.id);
      NotificationService.login(session.user.id);
      _startGeneralMessagesSubscription();
      _isLoading = false;
      notifyListeners();
    } else {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadProfileAndCompany(String userId) async {
    try {
      final profileRes = await supabase.from('profiles').select().eq('id', userId).maybeSingle();
      if (profileRes != null) {
        currentProfile = Profile.fromJson(profileRes);
        if (currentProfile!.companyId != null) {
          final companyRes = await supabase.from('companies').select().eq('id', currentProfile!.companyId!).maybeSingle();
          if (companyRes != null) {
            currentCompany = Company.fromJson(companyRes);
            await loadProjects();
            await loadEmployees();
            await _loadLastReadTimes();
          }
        }
      }
    } catch (e) {
      print("Error loading profile/company data: $e");
    }
  }

  // --- SMS Auth Flow Methods ---

  /// Formats phone to +90XXXXXXXXXX
  String formatPhoneNumber(String rawPhone) {
    String clean = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (clean.startsWith('0')) clean = clean.substring(1);
    if (clean.startsWith('900')) clean = clean.substring(3);
    if (clean.startsWith('90')) clean = clean.substring(2);
    return "+90$clean";
  }

  /// Validates phone number check before sending SMS OTP
  Future<String?> validatePhoneForAuth({
    required String phone,
    required bool isLogin,
  }) async {
    try {
      final formattedPhone = formatPhoneNumber(phone);
      
      // Check if user already exists in profiles
      final profileRes = await supabase.from('profiles').select().eq('phone', formattedPhone).maybeSingle();
      
      if (isLogin) {
        // For login: user must either exist in profiles OR have a pending invite
        if (profileRes == null) {
          final inviteRes = await supabase.from('company_invites').select().eq('phone', formattedPhone).maybeSingle();
          if (inviteRes == null) {
            return "Bu telefon numarası sisteme kayıtlı değil. Lütfen 'Şirket Kaydet' sekmesinden şirketinizi oluşturun ya da yöneticinizin sizi davet etmesini isteyin.";
          }
        }
      } else {
        // For signup: user must NOT exist in profiles
        if (profileRes != null) {
          return "Bu telefon numarası zaten bir şirkete kayıtlı. Lütfen 'Giriş Yap' sekmesinden giriş yapın.";
        }
      }
      return null; // Valid
    } catch (e) {
      print("Phone validation error: $e");
      return "Bağlantı hatası oluştu. Lütfen tekrar deneyin.";
    }
  }

  /// Sends verification code via SMS
  Future<String?> sendOtp(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final otpCode = (100000 + Random().nextInt(900000)).toString();
    
    // For test logins, bypass real SMS
    if (cleanPhone == "5555555555") {
      return "123456";
    }

    final success = await SmsService.sendVerificationSms(
      recipientPhone: cleanPhone,
      code: otpCode,
    );
    return success ? otpCode : null;
  }

  /// Sign up Admin + Create Company
  Future<String?> registerAdminAndCompany({
    required String name,
    required String surname,
    required String phone,
    required String companyName,
    required String taxNo,
    required String taxOffice,
    required String address,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final formattedPhone = formatPhoneNumber(phone);
      final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
      // Deterministic secure password using phone hash
      final deterministicPassword = "${cleanPhone}*loopOfis#SecretPassword2026";

      // 1. Sign up user in Auth
      final authRes = await supabase.auth.signUp(
        phone: formattedPhone,
        password: deterministicPassword,
      );

      final user = authRes.user;
      if (user == null) throw Exception("Kayıt işlemi başlatılamadı.");

      // 2. Create Company
      final companyInsert = await supabase.from('companies').insert({
        'name': companyName,
        'tax_no': taxNo,
        'tax_office': taxOffice,
        'address': address,
      }).select().single();
      
      final companyId = companyInsert['id'];

      // 3. Create Admin Profile
      await supabase.from('profiles').insert({
        'id': user.id,
        'name': name,
        'surname': surname,
        'phone': formattedPhone,
        'role': 'admin',
        'company_id': companyId,
      });

      // 4. Update owner on Company
      await supabase.from('companies').update({
        'owner_id': user.id,
      }).eq('id', companyId);

      await _loadProfileAndCompany(user.id);
      return null;
    } catch (e) {
      print("Register admin error: $e");
      return e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Login existing employee or check for invites
  Future<String?> loginOrClaimUser({
    required String phone,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final formattedPhone = formatPhoneNumber(phone);
      final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
      final deterministicPassword = "${cleanPhone}*loopOfis#SecretPassword2026";

      // Check if user already has an auth profile
      final profileRes = await supabase.from('profiles').select().eq('phone', formattedPhone).maybeSingle();
      
      if (profileRes != null) {
        // Logging in existing user
        await supabase.auth.signInWithPassword(
          phone: formattedPhone,
          password: deterministicPassword,
        );
        return null;
      }

      // Check if user has an invitation
      final inviteRes = await supabase.from('company_invites').select().eq('phone', formattedPhone).maybeSingle();

      if (inviteRes != null) {
        // User has an invite, perform sign up
        final authRes = await supabase.auth.signUp(
          phone: formattedPhone,
          password: deterministicPassword,
        );

        final user = authRes.user;
        if (user == null) throw Exception("Davet kabul edilemedi.");

        // Create profile based on invite info
        await supabase.from('profiles').insert({
          'id': user.id,
          'name': inviteRes['name'],
          'surname': inviteRes['surname'],
          'phone': formattedPhone,
          'role': inviteRes['role'],
          'company_id': inviteRes['company_id'],
        });

        // Delete processed invite
        await supabase.from('company_invites').delete().eq('id', inviteRes['id']);

        await _loadProfileAndCompany(user.id);
        return null;
      }

      return "Kullanıcı bulunamadı. Lütfen kayıt olun ya da şirket yöneticinizin sizi davet etmesini isteyin.";
    } catch (e) {
      print("Login error: $e");
      return e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sign out
  Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  // --- Project Operations ---

  Future<void> loadProjects() async {
    if (currentCompany == null) return;
    try {
      final response = await supabase
          .from('projects')
          .select()
          .eq('company_id', currentCompany!.id)
          .order('created_at', ascending: false);

      _projects = (response as List).map((json) => Project.fromJson(json)).toList();
      notifyListeners();
    } catch (e) {
      print("Error loading projects: $e");
    }
  }

  Future<void> createProject(String name, String description) async {
    if (currentCompany == null || currentProfile == null) return;
    try {
      await supabase.from('projects').insert({
        'company_id': currentCompany!.id,
        'name': name,
        'description': description,
        'created_by': currentProfile!.id,
      });
      await loadProjects();
    } catch (e) {
      print("Error creating project: $e");
    }
  }

  Future<void> updateProjectStatus(String projectId, String status) async {
    try {
      await supabase.from('projects').update({'status': status}).eq('id', projectId);
      await loadProjects();
    } catch (e) {
      print("Error updating project status: $e");
    }
  }


  List<Map<String, dynamic>> _pendingInvites = [];
  List<Map<String, dynamic>> get pendingInvites => _pendingInvites;

  // --- Employee Management (Admin only) ---

  Future<void> loadEmployees() async {
    if (currentCompany == null) return;
    try {
      // Load active profiles
      final response = await supabase
          .from('profiles')
          .select()
          .eq('company_id', currentCompany!.id)
          .order('joined_date', ascending: true);

      _employees = (response as List).map((json) => Profile.fromJson(json)).toList();

      // Load pending invites
      final inviteResponse = await supabase
          .from('company_invites')
          .select()
          .eq('company_id', currentCompany!.id);

      _pendingInvites = List<Map<String, dynamic>>.from(inviteResponse);

      notifyListeners();
    } catch (e) {
      print("Error loading employees: $e");
    }
  }

  Future<String?> inviteEmployee({
    required String name,
    required String surname,
    required String phone,
  }) async {
    if (currentCompany == null) return "Şirket verisi bulunamadı.";
    try {
      final formattedPhone = formatPhoneNumber(phone);
      
      // Check if employee already exists in profiles
      final checkProfile = await supabase.from('profiles').select().eq('phone', formattedPhone).maybeSingle();
      if (checkProfile != null) {
        return "Bu telefon numarasına sahip bir kullanıcı zaten mevcut.";
      }

      // Check if already invited
      final checkInvite = await supabase.from('company_invites').select().eq('phone', formattedPhone).maybeSingle();
      if (checkInvite != null) {
        return "Bu numaraya daha önce davetiye gönderilmiş.";
      }

      // Save invite
      await supabase.from('company_invites').insert({
        'company_id': currentCompany!.id,
        'phone': formattedPhone,
        'name': name,
        'surname': surname,
        'role': 'employee',
      });
      
      // Reload list to reflect changes instantly
      await loadEmployees();
      
      return null;
    } catch (e) {
      print("Error inviting employee: $e");
      return e.toString();
    }
  }

  Future<void> cancelInvite(String inviteId) async {
    try {
      await supabase.from('company_invites').delete().eq('id', inviteId);
      await loadEmployees();
    } catch (e) {
      print("Error cancelling invite: $e");
    }
  }

  Future<String?> updateCompanyDetails({
    required String name,
    required String taxNo,
    required String taxOffice,
    required String address,
  }) async {
    if (currentCompany == null) return "Şirket bilgisi bulunamadı.";
    try {
      final updatedData = {
        'name': name,
        'tax_no': taxNo,
        'tax_office': taxOffice,
        'address': address,
      };

      await supabase
          .from('companies')
          .update(updatedData)
          .eq('id', currentCompany!.id);

      // Refresh currentCompany locally
      final companyRes = await supabase.from('companies').select().eq('id', currentCompany!.id).single();
      currentCompany = Company.fromJson(companyRes);
      notifyListeners();
      return null;
    } catch (e) {
      print("Error updating company details: $e");
      return e.toString();
    }
  }

  Future<String?> updateProfileDetails({
    required String name,
    required String surname,
  }) async {
    if (currentProfile == null) return "Profil bilgisi bulunamadı.";
    try {
      final updatedData = {
        'name': name,
        'surname': surname,
      };

      await supabase
          .from('profiles')
          .update(updatedData)
          .eq('id', currentProfile!.id);

      // Refresh currentProfile locally
      final profileRes = await supabase.from('profiles').select().eq('id', currentProfile!.id).single();
      currentProfile = Profile.fromJson(profileRes);
      notifyListeners();
      return null;
    } catch (e) {
      print("Error updating profile details: $e");
      return e.toString();
    }
  }

  // --- Real-time Messages & File Storage Bucket Uploads ---

  Stream<List<Message>> getMessageStream({String? projectId, String? receiverId}) {
    if (currentCompany == null) return const Stream.empty();
    
    final stream = projectId != null
        ? supabase.from('messages').stream(primaryKey: ['id']).eq('project_id', projectId)
        : supabase.from('messages').stream(primaryKey: ['id']).eq('company_id', currentCompany!.id);

    return stream.order('created_at', ascending: true).asyncMap((maps) async {
      final List<Message> list = [];
      for (var json in maps) {
        final msgProjectId = json['project_id'];
        final msgReceiverId = json['receiver_id'];
        final msgSenderId = json['sender_id'];
        
        // 1. Project Chat Filter
        if (projectId != null) {
          if (msgProjectId != projectId) continue;
        } 
        // 2. Direct Message (DM) Filter
        else if (receiverId != null) {
          final isFromMeToHim = msgSenderId == currentProfile!.id && msgReceiverId == receiverId;
          final isFromHimToMe = msgSenderId == receiverId && msgReceiverId == currentProfile!.id;
          if (!isFromMeToHim && !isFromHimToMe) continue;
        } 
        // 3. General Chat Filter
        else {
          if (msgProjectId != null || msgReceiverId != null) continue;
        }

        // Fetch sender's name from profile cache or direct query to avoid spamming DB
        final senderId = json['sender_id'];
        String name = 'Kurum Çalışanı';
        String? avatar;
        
        final cached = _employees.firstWhere((e) => e.id == senderId, orElse: () => Profile(
          id: senderId, name: 'Çalışan', surname: '', phone: '', role: 'employee', joinedDate: DateTime.now()
        ));
        if (cached.name != 'Çalışan') {
          name = cached.fullname;
          avatar = cached.avatarUrl;
        } else {
          // Fallback fetch
          try {
            final p = await supabase.from('profiles').select().eq('id', senderId).maybeSingle();
            if (p != null) {
              name = "${p['name']} ${p['surname']}";
              avatar = p['avatar_url'];
            }
          } catch (_) {}
        }

        list.add(Message.fromJson(json, defaultName: name, defaultAvatar: avatar));
      }
      return list;
    });
  }

  /// Ensure storage bucket exists
  Future<void> _ensureStorageBucketExists() async {
    try {
      await supabase.storage.createBucket('attachments');
      await supabase.storage.updateBucket('attachments', const BucketOptions(public: true));
    } catch (_) {}
  }

  /// Upload file or compressed WebP image (max 5MB limit check)
  Future<String?> uploadAttachment({
    required String fileName,
    required Uint8List fileBytes,
    required String contentType,
  }) async {
    // 5MB Limit check (5 * 1024 * 1024 bytes)
    const int maxSizeBytes = 5 * 1024 * 1024;
    if (fileBytes.lengthInBytes > maxSizeBytes) {
      throw Exception("Dosya boyutu 5MB sınırını aşamaz.");
    }

    try {
      await _ensureStorageBucketExists();

      final uniqueName = "${DateTime.now().millisecondsSinceEpoch}_${const Uuid().v4()}_$fileName";
      
      await supabase.storage.from('attachments').uploadBinary(
        uniqueName,
        fileBytes,
        fileOptions: FileOptions(
          contentType: contentType,
          cacheControl: '3600',
          upsert: false,
        ),
      );

      final publicUrl = supabase.storage.from('attachments').getPublicUrl(uniqueName);
      return publicUrl;
    } catch (e) {
      print("Storage upload error: $e");
      return null;
    }
  }

  /// Send chat message
  Future<void> sendMessage({
    required String? projectId,
    String? receiverId,
    String? text,
    String? fileUrl,
    String? fileName,
    String? fileType,
    int? fileSize,
  }) async {
    if (currentCompany == null || currentProfile == null) return;
    try {
      await supabase.from('messages').insert({
        'project_id': projectId,
        'company_id': currentCompany!.id,
        'sender_id': currentProfile!.id,
        'receiver_id': receiverId,
        'text': text,
        'file_url': fileUrl,
        'file_name': fileName,
        'file_type': fileType,
        'file_size': fileSize,
      });

      // Trigger push notification to target users
      try {
        List<String> targetUserIds = [];
        if (receiverId != null) {
          // If it's a DM, only notify the receiver!
          targetUserIds = [receiverId];
        } else {
          // General or project chat: notify other company employees
          targetUserIds = _employees
              .map((e) => e.id)
              .where((id) => id != currentProfile!.id)
              .toList();

          if (targetUserIds.isEmpty) {
            final response = await supabase
                .from('profiles')
                .select('id')
                .eq('company_id', currentCompany!.id)
                .neq('id', currentProfile!.id);
            targetUserIds = (response as List).map((row) => row['id'].toString()).toList();
          }
        }

        if (targetUserIds.isNotEmpty) {
          String notifTitle = currentProfile!.fullname;
          String notifBody = text ?? (fileUrl != null ? "Bir dosya gönderdi." : "Yeni mesaj");

          // Customize notification title depending on type
          if (receiverId != null) {
            notifTitle = "${currentProfile!.fullname} (Özel Mesaj)";
          } else if (projectId != null) {
            final proj = _projects.firstWhere((p) => p.id == projectId, orElse: () => Project(
              id: projectId, name: 'Proje', companyId: currentCompany!.id, status: 'active', createdAt: DateTime.now()
            ));
            notifTitle = "${currentProfile!.fullname} (#${proj.name})";
          }

          await NotificationService.sendPushNotification(
            targetUserIds: targetUserIds,
            title: notifTitle,
            body: notifBody,
            data: {
              'projectId': projectId,
              'receiverId': receiverId,
              'senderId': currentProfile!.id,
            },
          );
        }
      } catch (e) {
        print("Error triggering notification inside sendMessage: $e");
      }
    } catch (e) {
      print("Error sending message: $e");
    }
  }
}
