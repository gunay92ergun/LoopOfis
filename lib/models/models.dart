class Company {
  final String id;
  final String name;
  final String? taxNo;
  final String? taxOffice;
  final String? address;
  final String? ownerId;
  final DateTime createdAt;

  Company({
    required this.id,
    required this.name,
    this.taxNo,
    this.taxOffice,
    this.address,
    this.ownerId,
    required this.createdAt,
  });

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      taxNo: json['tax_no'],
      taxOffice: json['tax_office'],
      address: json['address'],
      ownerId: json['owner_id'],
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
    );
  }
}

class Profile {
  final String id;
  final String name;
  final String surname;
  final String phone;
  final String? avatarUrl;
  final String role; // 'admin', 'employee'
  final String? companyId;
  final DateTime joinedDate;

  Profile({
    required this.id,
    required this.name,
    required this.surname,
    required this.phone,
    this.avatarUrl,
    required this.role,
    this.companyId,
    required this.joinedDate,
  });

  String get fullname => "$name $surname";

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      surname: json['surname'] ?? '',
      phone: json['phone'] ?? '',
      avatarUrl: json['avatar_url'],
      role: json['role'] ?? 'employee',
      companyId: json['company_id'],
      joinedDate: json['joined_date'] != null
          ? DateTime.parse(json['joined_date'])
          : DateTime.now(),
    );
  }
}

class Project {
  final String id;
  final String companyId;
  final String name;
  final String? description;
  final String status; // 'active', 'archived'
  final String? createdBy;
  final DateTime createdAt;

  Project({
    required this.id,
    required this.companyId,
    required this.name,
    this.description,
    required this.status,
    this.createdBy,
    required this.createdAt,
  });

  bool get isArchived => status == 'archived';

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] ?? '',
      companyId: json['company_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      status: json['status'] ?? 'active',
      createdBy: json['created_by'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

class Message {
  final String id;
  final String? projectId; // null means General Company Chat
  final String? receiverId; // null means not a direct message
  final String companyId;
  final String senderId;
  final String senderName;
  final String? senderAvatar;
  final String? text;
  final String? fileUrl;
  final String? fileName;
  final String? fileType;
  final int? fileSize;
  final DateTime createdAt;

  Message({
    required this.id,
    this.projectId,
    this.receiverId,
    required this.companyId,
    required this.senderId,
    required this.senderName,
    this.senderAvatar,
    this.text,
    this.fileUrl,
    this.fileName,
    this.fileType,
    this.fileSize,
    required this.createdAt,
  });

  bool get isImage => fileType != null && fileType!.startsWith('image/');
  bool get isFile => fileUrl != null && !isImage;

  factory Message.fromJson(Map<String, dynamic> json, {String? defaultName, String? defaultAvatar}) {
    final senderProfile = json['profiles'] as Map<String, dynamic>?;
    return Message(
      id: json['id'] ?? '',
      projectId: json['project_id'],
      receiverId: json['receiver_id'],
      companyId: json['company_id'] ?? '',
      senderId: json['sender_id'] ?? '',
      senderName: senderProfile != null 
          ? "${senderProfile['name'] ?? ''} ${senderProfile['surname'] ?? ''}".trim() 
          : (defaultName ?? 'Bilinmeyen Kullanıcı'),
      senderAvatar: senderProfile != null ? senderProfile['avatar_url'] : defaultAvatar,
      text: json['text'],
      fileUrl: json['file_url'],
      fileName: json['file_name'],
      fileType: json['file_type'],
      fileSize: json['file_size'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at']).toLocal()
          : DateTime.now(),
    );
  }
}
