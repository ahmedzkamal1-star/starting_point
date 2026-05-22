/// أنواع محتوى الدورة التعليمية
enum CourseItemType {
  video,
  pdf,
  exam,
  homework,
  live_session,
  audio,
  external_link,
  article,
  quiz,
}

/// نموذج عنصر الدورة (درس، فيديو، PDF، إلخ)
class CourseItem {
  final String id;
  final String title;
  final CourseItemType type;
  final String? url;
  final String? quizId;
  final String? duration;
  final int? order;
  final bool isLocked;
  final bool isCompleted;
  final bool canDownload;

  CourseItem({
    required this.id,
    required this.title,
    required this.type,
    this.url,
    this.quizId,
    this.duration,
    this.order,
    this.isLocked = false,
    this.isCompleted = false,
    this.canDownload = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'type': type.name,
      'url': url,
      'quiz_id': quizId,
      'duration': duration,
      'order': order,
      'is_locked': isLocked,
      'is_completed': isCompleted,
      'can_download': canDownload,
    };
  }

  factory CourseItem.fromMap(Map<String, dynamic> map) {
    return CourseItem(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      type: CourseItemType.values.firstWhere(
        (e) => e.name == (map['type'] ?? 'video'),
        orElse: () => CourseItemType.video,
      ),
      url: map['url'],
      quizId: map['quiz_id'],
      duration: map['duration'],
      order: (map['order'] as num?)?.toInt(),
      isLocked: map['is_locked'] ?? false,
      isCompleted: map['is_completed'] ?? false,
      canDownload: map['can_download'] ?? false,
    );
  }

  CourseItem copyWith({
    String? id,
    String? title,
    CourseItemType? type,
    String? url,
    String? quizId,
    String? duration,
    int? order,
    bool? isLocked,
    bool? isCompleted,
    bool? canDownload,
  }) {
    return CourseItem(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      url: url ?? this.url,
      quizId: quizId ?? this.quizId,
      duration: duration ?? this.duration,
      order: order ?? this.order,
      isLocked: isLocked ?? this.isLocked,
      isCompleted: isCompleted ?? this.isCompleted,
      canDownload: canDownload ?? this.canDownload,
    );
  }
}

/// نموذج أسبوع الدورة
class CourseWeek {
  final String id;
  final String title;
  final String? description;
  final List<CourseItem> items;
  final int? order;
  final DateTime? availableAt; // ✅ تاريخ فتح المحاضرة تلقائياً

  CourseWeek({
    required this.id,
    required this.title,
    this.description,
    required this.items,
    this.order,
    this.availableAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'items': items.map((x) => x.toMap()).toList(),
      'order': order,
      'available_at': availableAt?.toIso8601String(),
    };
  }

  factory CourseWeek.fromMap(Map<String, dynamic> map) {
    return CourseWeek(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      description: map['description'],
      items: (map['items'] as List?)
              ?.map((x) => CourseItem.fromMap(x as Map<String, dynamic>))
              .toList() ??
          [],
      order: map['order'],
      availableAt: map['available_at'] != null ? DateTime.tryParse(map['available_at']) : null,
    );
  }

  CourseWeek copyWith({
    String? id,
    String? title,
    String? description,
    List<CourseItem>? items,
    int? order,
    DateTime? availableAt,
  }) {
    return CourseWeek(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      items: items ?? this.items,
      order: order ?? this.order,
      availableAt: availableAt ?? this.availableAt,
    );
  }

  int get totalDuration => items.fold(0, (sum, item) {
    if (item.duration != null) {
      return sum + (int.tryParse(item.duration!) ?? 0);
    }
    return sum;
  });
}

/// نموذج الدورة التعليمية الكامل
class CourseModel {
  final String id;
  final String title;
  final String shortDescription;
  final String? longDescription;
  final String? coverImageUrl;
  final String? introVideoUrl;
  
  final String stage;
  final String year;
  final String subject;
  final String level;

  final List<String> targetNodeIds;
  final int? targetAgeMin;
  final int? targetAgeMax;

  final bool isFree;
  final double price;
  final double? discountedPrice;
  final String paymentSystem;
  final bool hasFreeTrial;
  final String? discountCode;
  final double discountPercent;

  final String audienceType;
  final String? targetStudents;
  final String? prerequisiteId;
  final List<String> prerequisites;

  final bool isSequential;
  final double minProgress;
  
  final int? maxStudents;
  final int enrolledCount;
  final int? expiryDays;
  final bool isArchived;
  final bool isPublished;
  final bool isPrivate;

  final double averageRating;
  final int reviewCount;
  
  final String? teacherId;
  final String teacherName;
  final String? teacherPhotoUrl;

  final List<CourseWeek> weeks;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? publishedAt;

  final List<String> tags;
  final List<String> whatYouWillLearn;
  final List<String> requirements;

  CourseModel({
    required this.id,
    required this.title,
    required this.shortDescription,
    this.longDescription,
    this.coverImageUrl,
    this.introVideoUrl,
    required this.stage,
    required this.year,
    required this.subject,
    required this.level,
    this.targetNodeIds = const [],
    this.targetAgeMin,
    this.targetAgeMax,
    required this.isFree,
    required this.price,
    this.discountedPrice,
    required this.paymentSystem,
    required this.hasFreeTrial,
    this.discountCode,
    this.discountPercent = 0,
    required this.audienceType,
    this.targetStudents,
    this.prerequisiteId,
    this.prerequisites = const [],
    required this.isSequential,
    required this.minProgress,
    this.maxStudents,
    this.enrolledCount = 0,
    this.expiryDays,
    this.isArchived = false,
    this.isPublished = false,
    this.isPrivate = false,
    this.averageRating = 0.0,
    this.reviewCount = 0,
    this.teacherId,
    this.teacherName = 'مدرس',
    this.teacherPhotoUrl,
    required this.weeks,
    required this.createdAt,
    this.updatedAt,
    this.publishedAt,
    this.tags = const [],
    this.whatYouWillLearn = const [],
    this.requirements = const [],
  });

  int get totalLessons => weeks.fold(0, (sum, week) => sum + week.items.length);
  int get totalDuration => weeks.fold(0, (sum, week) => sum + week.totalDuration);
  String get description => shortDescription; // إضافة هذا السطر لحل مشكلة التوافق
  bool get isFull => maxStudents != null && enrolledCount >= maxStudents!;
  double get currentPrice => (discountedPrice != null && discountedPrice! > 0) ? discountedPrice! : price;
  bool get hasDiscount => (discountedPrice != null && discountedPrice! > 0 && discountedPrice! < price);
  double get savedAmount => price - (discountedPrice ?? 0);
  String get imageUrl => coverImageUrl ?? '';
  
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'short_description': shortDescription,
      'long_description': longDescription,
      'cover_image_url': coverImageUrl,
      'intro_video_url': introVideoUrl,
      'stage': stage,
      'year': year,
      'subject': subject,
      'level': level,
      'target_node_ids': targetNodeIds,
      'target_age_min': targetAgeMin,
      'target_age_max': targetAgeMax,
      'is_free': isFree,
      'price': price,
      'discounted_price': discountedPrice,
      'payment_system': paymentSystem,
      'has_free_trial': hasFreeTrial,
      'discount_code': discountCode,
      'discount_percent': discountPercent,
      'audience_type': audienceType,
      'target_students': targetStudents,
      'prerequisite_id': prerequisiteId,
      'prerequisites': prerequisites,
      'is_sequential': isSequential,
      'min_progress': minProgress,
      'max_students': maxStudents,
      'enrolled_count': enrolledCount,
      'expiry_days': expiryDays,
      'is_archived': isArchived,
      'is_published': isPublished,
      'is_private': isPrivate,
      'average_rating': averageRating,
      'review_count': reviewCount,
      'teacher_id': teacherId,
      'teacher_name': teacherName,
      'teacher_photo_url': teacherPhotoUrl,
      'weeks': weeks.map((x) => x.toMap()).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'published_at': publishedAt?.toIso8601String(),
      'tags': tags,
      'what_you_will_learn': whatYouWillLearn,
      'requirements': requirements,
    };
  }

  factory CourseModel.fromMap(Map<String, dynamic> map, String id) {
    return CourseModel(
      id: id,
      title: map['title'] ?? '',
      shortDescription: map['short_description'] ?? '',
      longDescription: map['long_description'],
      coverImageUrl: map['cover_image_url'],
      introVideoUrl: map['intro_video_url'],
      stage: map['stage'] ?? '',
      year: map['year'] ?? '',
      subject: map['subject'] ?? '',
      level: map['level'] ?? '',
      targetNodeIds: map['target_node_ids'] is List
          ? List<String>.from(map['target_node_ids'])
          : (map['target_node_ids'] is String
              ? (map['target_node_ids'] as String)
                  .replaceAll('{', '')
                  .replaceAll('}', '')
                  .split(',')
                  .map((e) => e.trim().replaceAll('"', ''))
                  .where((e) => e.isNotEmpty)
                  .toList()
              : const []),
      targetAgeMin: (map['target_age_min'] as num?)?.toInt(),
      targetAgeMax: (map['target_age_max'] as num?)?.toInt(),
      isFree: map['is_free'] ?? false,
      price: (map['price'] as num?)?.toDouble() ?? (map['current_price'] as num?)?.toDouble() ?? 0.0,
      discountedPrice: (map['discounted_price'] as num?)?.toDouble() ?? (map['discount_price'] as num?)?.toDouble(),
      paymentSystem: map['payment_system'] ?? 'one_time',
      hasFreeTrial: map['has_free_trial'] ?? false,
      discountCode: map['discount_code'],
      discountPercent: (map['discount_percent'] as num?)?.toDouble() ?? 0.0,
      audienceType: map['audience_type'] ?? 'public',
      targetStudents: map['target_students'],
      prerequisiteId: map['prerequisite_id'],
      prerequisites: List<String>.from(map['prerequisites'] ?? []),
      isSequential: map['is_sequential'] ?? false,
      minProgress: (map['min_progress'] as num?)?.toDouble() ?? 0.0,
      maxStudents: map['max_students'],
      enrolledCount: (map['enrolled_count'] as num?)?.toInt() ?? 0,
      expiryDays: (map['expiry_days'] as num?)?.toInt(),
      isArchived: map['is_archived'] ?? false,
      isPublished: map['is_published'] ?? false,
      isPrivate: map['is_private'] ?? false,
      averageRating: (map['average_rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (map['review_count'] as num?)?.toInt() ?? 0,
      teacherId: map['teacher_id'],
      teacherName: map['teacher_name'] ?? 'مدرس',
      teacherPhotoUrl: map['teacher_photo_url'],
      weeks: (map['weeks'] as List?)
              ?.map((w) => CourseWeek.fromMap(w as Map<String, dynamic>))
              .toList() ??
          [],
      createdAt: _parseDate(map['created_at']),
      updatedAt: _parseDateNullable(map['updated_at']),
      publishedAt: _parseDateNullable(map['published_at']),
      tags: (map['tags'] as List?)?.map((t) => t.toString()).toList() ?? [],
      whatYouWillLearn: (map['what_you_will_learn'] as List?)
              ?.map((l) => l.toString())
              .toList() ??
          [],
      requirements: (map['requirements'] as List?)
              ?.map((r) => r.toString())
              .toList() ??
          [],
    );
  }

  static DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  static DateTime? _parseDateNullable(dynamic value) {
    if (value == null) return null;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  CourseModel copyWith({
    String? id,
    String? title,
    String? shortDescription,
    String? longDescription,
    String? coverImageUrl,
    String? introVideoUrl,
    String? stage,
    String? year,
    String? subject,
    String? level,
    List<String>? targetNodeIds,
    int? targetAgeMin,
    int? targetAgeMax,
    bool? isFree,
    double? price,
    double? discountedPrice,
    String? paymentSystem,
    bool? hasFreeTrial,
    String? discountCode,
    double? discountPercent,
    String? audienceType,
    String? targetStudents,
    String? prerequisiteId,
    List<String>? prerequisites,
    bool? isSequential,
    double? minProgress,
    int? maxStudents,
    int? enrolledCount,
    int? expiryDays,
    bool? isArchived,
    bool? isPublished,
    bool? isPrivate,
    double? averageRating,
    int? reviewCount,
    String? teacherId,
    String? teacherName,
    String? teacherPhotoUrl,
    List<CourseWeek>? weeks,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? publishedAt,
    List<String>? tags,
    List<String>? whatYouWillLearn,
    List<String>? requirements,
  }) {
    return CourseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      shortDescription: shortDescription ?? this.shortDescription,
      longDescription: longDescription ?? this.longDescription,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      introVideoUrl: introVideoUrl ?? this.introVideoUrl,
      stage: stage ?? this.stage,
      year: year ?? this.year,
      subject: subject ?? this.subject,
      level: level ?? this.level,
      targetNodeIds: targetNodeIds ?? this.targetNodeIds,
      targetAgeMin: targetAgeMin ?? this.targetAgeMin,
      targetAgeMax: targetAgeMax ?? this.targetAgeMax,
      isFree: isFree ?? this.isFree,
      price: price ?? this.price,
      discountedPrice: discountedPrice ?? this.discountedPrice,
      paymentSystem: paymentSystem ?? this.paymentSystem,
      hasFreeTrial: hasFreeTrial ?? this.hasFreeTrial,
      discountCode: discountCode ?? this.discountCode,
      discountPercent: discountPercent ?? this.discountPercent,
      audienceType: audienceType ?? this.audienceType,
      targetStudents: targetStudents ?? this.targetStudents,
      prerequisiteId: prerequisiteId ?? this.prerequisiteId,
      prerequisites: prerequisites ?? this.prerequisites,
      isSequential: isSequential ?? this.isSequential,
      minProgress: minProgress ?? this.minProgress,
      maxStudents: maxStudents ?? this.maxStudents,
      enrolledCount: enrolledCount ?? this.enrolledCount,
      expiryDays: expiryDays ?? this.expiryDays,
      isArchived: isArchived ?? this.isArchived,
      isPublished: isPublished ?? this.isPublished,
      isPrivate: isPrivate ?? this.isPrivate,
      averageRating: averageRating ?? this.averageRating,
      reviewCount: reviewCount ?? this.reviewCount,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      teacherPhotoUrl: teacherPhotoUrl ?? this.teacherPhotoUrl,
      weeks: weeks ?? this.weeks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      publishedAt: publishedAt ?? this.publishedAt,
      tags: tags ?? this.tags,
      whatYouWillLearn: whatYouWillLearn ?? this.whatYouWillLearn,
      requirements: requirements ?? this.requirements,
    );
  }
}

