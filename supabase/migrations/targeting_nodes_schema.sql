-- 1. جدول التصنيفات الشجري الموحد
CREATE TABLE IF NOT EXISTS targeting_nodes (
  id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::TEXT,
  name TEXT NOT NULL,
  name_en TEXT,
  parent_id TEXT REFERENCES targeting_nodes(id) ON DELETE CASCADE,
  level INTEGER DEFAULT 0,
  display_order INTEGER DEFAULT 0,
  age_min INTEGER,
  age_max INTEGER,
  icon_url TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  metadata JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- الفهارس لتسريع العمليات
CREATE INDEX IF NOT EXISTS idx_targeting_nodes_parent_id ON targeting_nodes(parent_id);
CREATE INDEX IF NOT EXISTS idx_targeting_nodes_level ON targeting_nodes(level);
CREATE INDEX IF NOT EXISTS idx_targeting_nodes_is_active ON targeting_nodes(is_active);

-- 2. عرض شجرة التصنيف بالكامل مع المسار المجمع (Path)
CREATE OR REPLACE VIEW targeting_tree AS
WITH RECURSIVE tree AS (
  SELECT 
    id, name, name_en, parent_id, level, display_order, 
    age_min, age_max, icon_url, is_active, metadata,
    ARRAY[id] as path_ids,
    ARRAY[name] as path_names
  FROM targeting_nodes
  WHERE parent_id IS NULL
  
  UNION ALL
  
  SELECT 
    n.id, n.name, n.name_en, n.parent_id, n.level, n.display_order,
    n.age_min, n.age_max, n.icon_url, n.is_active, n.metadata,
    t.path_ids || n.id,
    t.path_names || n.name
  FROM targeting_nodes n
  INNER JOIN tree t ON n.parent_id = t.id
)
SELECT * FROM tree ORDER BY path_ids;

-- 3. تحديث جدول الكورسات لدعم التصنيفات والسن المحددين
ALTER TABLE courses ADD COLUMN IF NOT EXISTS target_node_ids TEXT[] DEFAULT '{}';
ALTER TABLE courses ADD COLUMN IF NOT EXISTS target_age_min INTEGER;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS target_age_max INTEGER;
CREATE INDEX IF NOT EXISTS idx_courses_target_node_ids ON courses USING GIN (target_node_ids);

-- 4. تحديث جدول المستخدمين (profiles) لدعم المسار التعليمي والعمر
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS academic_node_ids TEXT[] DEFAULT '{}';
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS birth_date DATE;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS age INTEGER;
