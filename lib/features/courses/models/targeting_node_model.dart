class TargetingNode {
  final String id;
  final String name;
  final String? nameEn;
  final String? parentId;
  final int level;
  final int displayOrder;
  final int? ageMin;
  final int? ageMax;
  final String? iconUrl;
  final bool isActive;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;
  final DateTime? updatedAt;
  
  // حقول اختيارية للمسار المجمع عند استخدام الـ View
  final List<String> pathIds;
  final List<String> pathNames;

  TargetingNode({
    required this.id,
    required this.name,
    this.nameEn,
    this.parentId,
    this.level = 0,
    this.displayOrder = 0,
    this.ageMin,
    this.ageMax,
    this.iconUrl,
    this.isActive = true,
    this.metadata = const {},
    required this.createdAt,
    this.updatedAt,
    this.pathIds = const [],
    this.pathNames = const [],
  });

  bool get isRoot => parentId == null;

  factory TargetingNode.fromMap(Map<String, dynamic> map, String id) {
    // معالجة مصفوفة المسارات من PostgreSQL (يمكن أن تكون String أو List)
    List<String> parsePgArray(dynamic value) {
      if (value == null) return const [];
      if (value is List) return value.map((e) => e.toString()).toList();
      if (value is String) {
        String s = value.trim();
        if (s.startsWith('{') && s.endsWith('}')) {
          s = s.substring(1, s.length - 1);
          if (s.isEmpty) return const [];
          return s.split(',').map((e) => e.trim().replaceAll('"', '')).toList();
        }
      }
      return const [];
    }

    return TargetingNode(
      id: id,
      name: map['name'] ?? '',
      nameEn: map['name_en'],
      parentId: map['parent_id'],
      level: (map['level'] as num?)?.toInt() ?? 0,
      displayOrder: (map['display_order'] as num?)?.toInt() ?? 0,
      ageMin: (map['age_min'] as num?)?.toInt(),
      ageMax: (map['age_max'] as num?)?.toInt(),
      iconUrl: map['icon_url'],
      isActive: map['is_active'] ?? true,
      metadata: map['metadata'] is Map<String, dynamic> 
          ? Map<String, dynamic>.from(map['metadata']) 
          : const {},
      createdAt: map['created_at'] != null 
          ? DateTime.tryParse(map['created_at']) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at']) : null,
      pathIds: parsePgArray(map['path_ids']),
      pathNames: parsePgArray(map['path_names']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'name_en': nameEn,
      'parent_id': parentId,
      'level': level,
      'display_order': displayOrder,
      'age_min': ageMin,
      'age_max': ageMax,
      'icon_url': iconUrl,
      'is_active': isActive,
      'metadata': metadata,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  TargetingNode copyWith({
    String? name,
    String? nameEn,
    String? parentId,
    int? level,
    int? displayOrder,
    int? ageMin,
    int? ageMax,
    String? iconUrl,
    bool? isActive,
    Map<String, dynamic>? metadata,
  }) {
    return TargetingNode(
      id: id,
      name: name ?? this.name,
      nameEn: nameEn ?? this.nameEn,
      parentId: parentId ?? this.parentId,
      level: level ?? this.level,
      displayOrder: displayOrder ?? this.displayOrder,
      ageMin: ageMin ?? this.ageMin,
      ageMax: ageMax ?? this.ageMax,
      iconUrl: iconUrl ?? this.iconUrl,
      isActive: isActive ?? this.isActive,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      pathIds: pathIds,
      pathNames: pathNames,
    );
  }
}

class TargetingPath {
  final List<String> nodeIds;
  final List<String> nodeNames;

  TargetingPath({required this.nodeIds, required this.nodeNames});

  String get fullPath => nodeNames.isEmpty ? 'عام' : nodeNames.join(' ← ');
}
