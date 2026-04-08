export '../../../core/models/user_role.dart';
import '../../../core/models/user_role.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phone;
  final UserRole role;
  final bool isFrozen;
  final int points;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    this.phone = '',
    this.role = UserRole.student,
    this.isFrozen = false,
    this.points = 0,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.name == map['role'],
        orElse: () => UserRole.student,
      ),
      isFrozen: map['isFrozen'] ?? false,
      points: map['points'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'name': name,
      'phone': phone,
      'role': role.name,
      'isFrozen': isFrozen,
      'points': points,
    };
  }
}
