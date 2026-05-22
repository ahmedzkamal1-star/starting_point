
/// نموذج التقييمات والمراجعات
class ReviewModel {
  final String id;
  final String courseId;
  final String userId;
  final String userName;
  final String? userPhotoUrl;
  final double rating;
  final String comment;
  final List<String> images;
  final String? reply;
  final DateTime timestamp;
  final DateTime? updatedAt;
  final int helpfulCount;
  final List<String> helpfulUsers;
  final bool isVerifiedPurchase;
  final bool isApproved;

  ReviewModel({
    required this.id,
    required this.courseId,
    required this.userId,
    required this.userName,
    this.userPhotoUrl,
    required this.rating,
    required this.comment,
    this.images = const [],
    this.reply,
    required this.timestamp,
    this.updatedAt,
    this.helpfulCount = 0,
    this.helpfulUsers = const [],
    this.isVerifiedPurchase = false,
    this.isApproved = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'courseId': courseId,
      'userId': userId,
      'userName': userName,
      'userPhotoUrl': userPhotoUrl,
      'rating': rating,
      'comment': comment,
      'images': images,
      'reply': reply,
      'timestamp': timestamp.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'helpfulCount': helpfulCount,
      'helpfulUsers': helpfulUsers,
      'isVerifiedPurchase': isVerifiedPurchase,
      'isApproved': isApproved,
    };
  }

  factory ReviewModel.fromMap(Map<String, dynamic> map, String id) {
    return ReviewModel(
      id: id,
      courseId: map['courseId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      userPhotoUrl: map['userPhotoUrl'],
      rating: (map['rating'] ?? 0.0).toDouble(),
      comment: map['comment'] ?? '',
      images: List<String>.from(map['images'] ?? []),
      reply: map['reply'],
      timestamp: map['timestamp'] != null ? DateTime.tryParse(map['timestamp']) ?? DateTime.now() : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? DateTime.tryParse(map['updatedAt']) 
          : null,
      helpfulCount: map['helpfulCount'] ?? 0,
      helpfulUsers: List<String>.from(map['helpfulUsers'] ?? []),
      isVerifiedPurchase: map['isVerifiedPurchase'] ?? false,
      isApproved: map['isApproved'] ?? true,
    );
  }

  ReviewModel copyWith({
    String? id,
    String? courseId,
    String? userId,
    String? userName,
    String? userPhotoUrl,
    double? rating,
    String? comment,
    List<String>? images,
    String? reply,
    DateTime? timestamp,
    DateTime? updatedAt,
    int? helpfulCount,
    List<String>? helpfulUsers,
    bool? isVerifiedPurchase,
    bool? isApproved,
  }) {
    return ReviewModel(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userPhotoUrl: userPhotoUrl ?? this.userPhotoUrl,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      images: images ?? this.images,
      reply: reply ?? this.reply,
      timestamp: timestamp ?? this.timestamp,
      updatedAt: updatedAt ?? this.updatedAt,
      helpfulCount: helpfulCount ?? this.helpfulCount,
      helpfulUsers: helpfulUsers ?? this.helpfulUsers,
      isVerifiedPurchase: isVerifiedPurchase ?? this.isVerifiedPurchase,
      isApproved: isApproved ?? this.isApproved,
    );
  }
}
