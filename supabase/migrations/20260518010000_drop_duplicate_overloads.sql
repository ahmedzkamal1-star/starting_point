-- Migration to resolve PostgreSQL function overloading / PGRST203 Multiple Choices error for secure_course_purchase_v2 and secure_free_enrollment_v2
-- Created on 2026-05-18T13:26:00Z

-- 1. Drop all possible overloads for secure_course_purchase_v2
DROP FUNCTION IF EXISTS secure_course_purchase_v2(TEXT, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS secure_course_purchase_v2(UUID, UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS secure_course_purchase_v2(TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS secure_course_purchase_v2(UUID, UUID) CASCADE;

-- 2. Drop all possible overloads for secure_free_enrollment_v2
DROP FUNCTION IF EXISTS secure_free_enrollment_v2(TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS secure_free_enrollment_v2(UUID, UUID) CASCADE;

-- 3. Recreate secure_course_purchase_v2 with standard TEXT input types and robust inner casting
CREATE OR REPLACE FUNCTION secure_course_purchase_v2(
  p_user_id TEXT,
  p_course_id TEXT,
  p_coupon_code TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_uuid UUID;
  v_course_uuid UUID;
  v_course_price NUMERIC;
  v_course_title TEXT;
  v_teacher_id UUID;
  v_teacher_name TEXT;
  v_discount NUMERIC := 0.0;
  v_final_price NUMERIC;
  v_student_balance NUMERIC;
  v_student_name TEXT;
  v_enrolled_courses TEXT[];
  v_platform_percent NUMERIC := 10.0;
  v_platform_fee NUMERIC;
  v_teacher_net NUMERIC;
  v_settings_data JSONB;
  v_coupon_record RECORD;
BEGIN
  -- Safe casting to UUID to prevent silent failures due to type mismatch
  BEGIN
    v_user_uuid := p_user_id::UUID;
    v_course_uuid := p_course_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف المستخدم أو الكورس غير صالح.');
  END;

  -- 1. Fetch student profile details
  SELECT balance, name, COALESCE(enrolled_courses, ARRAY[]::TEXT[])
  INTO v_student_balance, v_student_name, v_enrolled_courses
  FROM profiles
  WHERE id = v_user_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الملف الشخصي للطالب.');
  END IF;

  -- 2. Verify if student is already enrolled in the course
  IF p_course_id = ANY(v_enrolled_courses) THEN
    RETURN jsonb_build_object('success', false, 'message', 'أنت مشترك بالفعل في هذا الكورس.');
  END IF;

  -- 3. Fetch course details
  SELECT price, title, teacher_id
  INTO v_course_price, v_course_title, v_teacher_id
  FROM courses
  WHERE id = v_course_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الكورس.');
  END IF;

  -- Fetch teacher name
  SELECT name INTO v_teacher_name FROM profiles WHERE id = v_teacher_id;
  v_teacher_name := COALESCE(v_teacher_name, 'معلم');

  v_final_price := v_course_price;

  -- 4. Apply discount coupon if valid
  IF p_coupon_code IS NOT NULL AND p_coupon_code <> '' THEN
    SELECT * INTO v_coupon_record 
    FROM coupons 
    WHERE code = p_coupon_code AND is_active = true AND (course_id = v_course_uuid OR course_id IS NULL);
    
    IF FOUND THEN
      IF v_coupon_record.discount_type = 'percentage' THEN
        v_discount := v_final_price * (v_coupon_record.discount_value / 100.0);
      ELSE
        v_discount := v_coupon_record.discount_value;
      END IF;
      
      v_final_price := GREATEST(0.0, v_final_price - v_discount);
    END IF;
  END IF;

  -- 5. Verify student balance
  IF v_student_balance < v_final_price THEN
    RETURN jsonb_build_object('success', false, 'message', 'رصيدك غير كافٍ لشراء هذا الكورس.');
  END IF;

  -- Fetch platform fee percentage from settings
  SELECT data INTO v_settings_data FROM settings WHERE id = 'general';
  IF v_settings_data IS NOT NULL AND v_settings_data ? 'platformFeePercent' THEN
    v_platform_percent := (v_settings_data->>'platformFeePercent')::NUMERIC;
  END IF;

  -- Calculate profit distribution
  v_platform_fee := v_final_price * (v_platform_percent / 100.0);
  v_teacher_net := v_final_price - v_platform_fee;

  -- 6. Perform atomic balance deduction and credit updates
  
  -- Deduct student balance and add course to enrolled list
  UPDATE profiles 
  SET 
    balance = balance - v_final_price,
    enrolled_courses = array_append(enrolled_courses, p_course_id)
  WHERE id = v_user_uuid;

  -- Credit teacher balance
  UPDATE profiles
  SET balance = balance + v_teacher_net
  WHERE id = v_teacher_id;

  -- Record paid transaction entry
  INSERT INTO transactions (
    user_id,
    student_name,
    amount,
    platform_fee,
    teacher_net,
    description,
    type,
    item_id,
    course_name,
    teacher_name,
    timestamp
  ) VALUES (
    v_user_uuid,
    v_student_name,
    v_final_price,
    v_platform_fee,
    v_teacher_net,
    'شراء كورس: ' || v_course_title,
    'purchase',
    p_course_id,
    v_course_title,
    v_teacher_name,
    NOW()
  );

  RETURN jsonb_build_object(
    'success', true, 
    'message', 'تم الاشتراك في الكورس بنجاح! 🎉',
    'final_price', v_final_price
  );

EXCEPTION WHEN OTHERS THEN
  RETURN jsonb_build_object('success', false, 'message', 'فشلت معالجة الشراء: ' || SQLERRM);
END;
$$;

-- 4. Recreate secure_free_enrollment_v2 with standard TEXT input types and robust inner casting
CREATE OR REPLACE FUNCTION secure_free_enrollment_v2(
  p_user_id TEXT,
  p_course_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_uuid UUID;
  v_course_uuid UUID;
  v_course_title TEXT;
  v_student_name TEXT;
  v_enrolled_courses TEXT[];
  v_teacher_id UUID;
  v_teacher_name TEXT;
BEGIN
  -- Safe casting to UUID to prevent silent failures due to type mismatch
  BEGIN
    v_user_uuid := p_user_id::UUID;
    v_course_uuid := p_course_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف المستخدم أو الكورس غير صالح.');
  END;

  -- 1. Fetch student details
  SELECT name, COALESCE(enrolled_courses, ARRAY[]::TEXT[])
  INTO v_student_name, v_enrolled_courses
  FROM profiles
  WHERE id = v_user_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الملف الشخصي للطالب.');
  END IF;

  -- 2. Verify if student is already enrolled in the course
  IF p_course_id = ANY(v_enrolled_courses) THEN
    RETURN jsonb_build_object('success', false, 'message', 'أنت مشترك بالفعل في هذا الكورس.');
  END IF;

  -- 3. Fetch course details
  SELECT title, teacher_id
  INTO v_course_title, v_teacher_id
  FROM courses
  WHERE id = v_course_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الكورس.');
  END IF;

  -- Fetch teacher name
  SELECT name INTO v_teacher_name FROM profiles WHERE id = v_teacher_id;
  v_teacher_name := COALESCE(v_teacher_name, 'معلم');

  -- 4. Perform atomic enrollment updates
  UPDATE profiles 
  SET enrolled_courses = array_append(enrolled_courses, p_course_id)
  WHERE id = v_user_uuid;

  -- Record free enrollment transaction with amount = 0
  INSERT INTO transactions (
    user_id,
    student_name,
    amount,
    platform_fee,
    teacher_net,
    description,
    type,
    item_id,
    course_name,
    teacher_name,
    timestamp
  ) VALUES (
    v_user_uuid,
    v_student_name,
    0.0,
    0.0,
    0.0,
    'التحاق مجاني بكورس: ' || v_course_title,
    'free_enrollment',
    p_course_id,
    v_course_title,
    v_teacher_name,
    NOW()
  );

  RETURN jsonb_build_object(
    'success', true, 
    'message', 'تم الالتحاق بالكورس المجاني بنجاح! 🎉'
  );

EXCEPTION WHEN OTHERS THEN
  RETURN jsonb_build_object('success', false, 'message', 'فشلت معالجة الالتحاق: ' || SQLERRM);
END;
$$;
