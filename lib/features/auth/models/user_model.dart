export 'package:one_pixel/core/models/user_role.dart';
import 'package:one_pixel/core/models/user_role.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phone;
  final UserRole role;
  final bool isFrozen;
  final int points;
  final int totalPoints; // ✅ إجمالي النقاط (Lifetime)
  final double balance;
  final List<String> wishlist;
  final List<String> enrolledCourses;
  final List<String> completedItems;
  final bool isApproved; 
  final bool isPremium;
  final String? photoUrl;
  final String? selectedFrame;
  final String? selectedBadge; // ✅ الوسام المختار
  final List<String> unlockedFrames;
  final List<String> unlockedBadges;
  final String? deviceId;
  final String? bio;
  final String? specialization;
  final String? stage; // ✅ المرحلة الدراسية
  final String? year;  // ✅ السنة الدراسية
  final List<String> academicNodeIds;
  final DateTime? birthDate;
  final int? age;
  final bool isProfileHidden;
  final String? paymentDetails;
  final int violationCount;
  final DateTime? bannedUntil;
  final int streak; // ✅ عدد أيام التتابع

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    this.phone = '',
    this.role = UserRole.student,
    this.isFrozen = false,
    this.isApproved = false, 
    this.isPremium = false,
    this.points = 0,
    this.totalPoints = 0,
    this.balance = 0.0,
    this.wishlist = const [],
    this.enrolledCourses = const [],
    this.completedItems = const [],
    this.photoUrl,
    this.selectedFrame,
    this.selectedBadge,
    this.unlockedFrames = const [],
    this.unlockedBadges = const [],
    this.deviceId,
    this.bio,
    this.specialization,
    this.stage,
    this.year,
    this.academicNodeIds = const [],
    this.birthDate,
    this.age,
    this.isProfileHidden = false,
    this.paymentDetails,
     this.violationCount = 0,
    this.bannedUntil,
    this.streak = 0,
  });

  static List<String> _parsePostgresArray(dynamic value) {
    if (value == null) return const [];
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    if (value is String) {
      String s = value.trim();
      if (s.startsWith('{') && s.endsWith('}')) {
        s = s.substring(1, s.length - 1);
        if (s.isEmpty) return const [];
        return s.split(',').map((e) {
          String clean = e.trim();
          if (clean.startsWith('"') && clean.endsWith('"')) {
            clean = clean.substring(1, clean.length - 1);
          }
          return clean;
        }).toList();
      }
    }
    return const [];
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.name.toLowerCase() == map['role']?.toString().toLowerCase(),
        orElse: () => UserRole.student,
      ),
      isFrozen: map['is_frozen'] ?? false,
      isApproved: map['is_approved'] ?? false,
      isPremium: map['is_premium'] ?? false,
      points: (map['points'] ?? 0).toInt(),
      totalPoints: (map['total_points'] ?? 0).toInt(),
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      wishlist: _parsePostgresArray(map['wishlist']),
      enrolledCourses: _parsePostgresArray(map['enrolled_courses']),
      completedItems: _parsePostgresArray(map['completed_items']),
      photoUrl: map['photo_url'],
      selectedFrame: map['selected_frame'],
      selectedBadge: map['selected_badge'],
      unlockedFrames: _parsePostgresArray(map['unlocked_frames']),
      unlockedBadges: _parsePostgresArray(map['unlocked_badges']),
      deviceId: map['device_id'],
      bio: map['bio'],
      specialization: map['specialization'],
      stage: map['stage'],
      year: map['year'],
      academicNodeIds: _parsePostgresArray(map['academic_node_ids']),
      birthDate: map['birth_date'] != null ? DateTime.tryParse(map['birth_date'].toString()) : null,
      age: (map['age'] as num?)?.toInt(),
      isProfileHidden: map['is_profile_hidden'] ?? false,
      paymentDetails: map['payment_details'],
      violationCount: (map['violation_count'] ?? 0).toInt(),
      bannedUntil: map['banned_until'] != null ? DateTime.parse(map['banned_until']) : null,
      streak: (map['streak'] ?? 0).toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'name': name,
      'phone': phone,
      'role': role.name,
      'is_frozen': isFrozen,
      'is_approved': isApproved,
      'is_premium': isPremium,
      'points': points,
      'total_points': totalPoints,
      'balance': balance,
      'wishlist': wishlist,
      'enrolled_courses': enrolledCourses,
      'completed_items': completedItems,
      'photo_url': photoUrl,
      'selected_frame': selectedFrame,
      'selected_badge': selectedBadge,
      'unlocked_frames': unlockedFrames,
      'unlocked_badges': unlockedBadges,
      'device_id': deviceId,
      'bio': bio,
      'specialization': specialization,
      'stage': stage,
      'year': year,
      'academic_node_ids': academicNodeIds,
      'birth_date': birthDate?.toIso8601String(),
      'age': age,
      'is_profile_hidden': isProfileHidden,
      'payment_details': paymentDetails,
      'violation_count': violationCount,
      'banned_until': bannedUntil?.toIso8601String(),
      'streak': streak,
    };
  }

  UserModel copyWith({
    String? email,
    String? name,
    String? phone,
    UserRole? role,
    bool? isFrozen,
    bool? isApproved,
    bool? isPremium,
    int? points,
    int? totalPoints,
    double? balance,
    List<String>? wishlist,
    List<String>? enrolledCourses,
    List<String>? completedItems,
    String? photoUrl,
    String? selectedFrame,
    String? selectedBadge,
    List<String>? unlockedFrames,
    List<String>? unlockedBadges,
    String? deviceId,
    String? bio,
    String? specialization,
    String? stage,
    String? year,
    List<String>? academicNodeIds,
    DateTime? birthDate,
    int? age,
    bool? isProfileHidden,
    String? paymentDetails,
    int? violationCount,
    DateTime? bannedUntil,
    int? streak,
  }) {
    return UserModel(
      uid: uid,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      isFrozen: isFrozen ?? this.isFrozen,
      isApproved: isApproved ?? this.isApproved,
      isPremium: isPremium ?? this.isPremium,
      points: points ?? this.points,
      totalPoints: totalPoints ?? this.totalPoints,
      balance: balance ?? this.balance,
      wishlist: wishlist ?? this.wishlist,
      enrolledCourses: enrolledCourses ?? this.enrolledCourses,
      completedItems: completedItems ?? this.completedItems,
      photoUrl: photoUrl ?? this.photoUrl,
      selectedFrame: selectedFrame ?? this.selectedFrame,
      selectedBadge: selectedBadge ?? this.selectedBadge,
      unlockedFrames: unlockedFrames ?? this.unlockedFrames,
      unlockedBadges: unlockedBadges ?? this.unlockedBadges,
      deviceId: deviceId ?? this.deviceId,
      bio: bio ?? this.bio,
      specialization: specialization ?? this.specialization,
      stage: stage ?? this.stage,
      year: year ?? this.year,
      academicNodeIds: academicNodeIds ?? this.academicNodeIds,
      birthDate: birthDate ?? this.birthDate,
      age: age ?? this.age,
      isProfileHidden: isProfileHidden ?? this.isProfileHidden,
      paymentDetails: paymentDetails ?? this.paymentDetails,
      violationCount: violationCount ?? this.violationCount,
      bannedUntil: bannedUntil ?? this.bannedUntil,
      streak: streak ?? this.streak,
    );
  }
}

