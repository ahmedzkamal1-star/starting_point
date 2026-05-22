-- Enhance coupon system to support fixed/percent discount types, expiry dates, and course restrictions
-- Created on 2026-05-18T14:15:00Z

-- 1. Add course_id column to coupons if it doesn't exist to allow course-specific coupons
ALTER TABLE coupons ADD COLUMN IF NOT EXISTS course_id UUID REFERENCES courses(id) ON DELETE SET NULL;

-- 2. Update secure_course_purchase_v2 function to implement advanced validation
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
  v_student_balance NUMERIC;
  v_student_name TEXT;
  v_enrolled_courses TEXT[];
  v_course_price NUMERIC;
  v_course_title TEXT;
  v_teacher_id UUID;
  
  -- Coupon variables
  v_coupon_id UUID;
  v_coupon_active BOOLEAN;
  v_max_uses INT;
  v_current_uses INT;
  v_banned_students TEXT[];
  v_coupon_type TEXT; -- 'percent', 'fixed'
  v_coupon_value NUMERIC;
  v_discount_percent DOUBLE PRECISION;
  v_coupon_course_id UUID;
  v_expiry_date TIMESTAMPTZ;

  v_final_price NUMERIC;
  v_platform_fee NUMERIC;
  v_teacher_net NUMERIC;
  v_teacher_name TEXT;
BEGIN
  -- Cast inputs robustly
  BEGIN
    v_user_uuid := p_user_id::UUID;
    v_course_uuid := p_course_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف المستخدم أو الكورس غير صالح.');
  END;

  -- 1. Fetch student profile details (With row-level locking)
  SELECT COALESCE(balance, 0.0), name, COALESCE(enrolled_courses, ARRAY[]::TEXT[])
  INTO v_student_balance, v_student_name, v_enrolled_courses
  FROM profiles
  WHERE id = v_user_uuid
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الملف الشخصي للطالب.');
  END IF;

  -- 2. Check if already enrolled
  IF p_course_id = ANY(v_enrolled_courses) THEN
    RETURN jsonb_build_object('success', true, 'message', 'أنت مشترك بالفعل في هذا الكورس! 🎉');
  END IF;

  -- 3. Fetch course details
  SELECT COALESCE(COALESCE(NULLIF(discounted_price, 0.0), price), 0.0), title, teacher_id, teacher_name
  INTO v_course_price, v_course_title, v_teacher_id, v_teacher_name
  FROM courses
  WHERE id = v_course_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الكورس غير موجود أو غير متاح حالياً.');
  END IF;

  v_final_price := v_course_price;

  -- 4. Advanced Coupon validation and discount application
  IF p_coupon_code IS NOT NULL AND p_coupon_code <> '' THEN
    SELECT 
      id, is_active, max_uses, current_uses, banned_students, 
      type, value, discount_percent, course_id, expiry_date
    INTO 
      v_coupon_id, v_coupon_active, v_max_uses, v_current_uses, v_banned_students,
      v_coupon_type, v_coupon_value, v_discount_percent, v_coupon_course_id, v_expiry_date
    FROM coupons
    WHERE code = p_coupon_code;

    IF NOT FOUND THEN
      RETURN jsonb_build_object('success', false, 'message', 'الكوبون المدخل غير موجود.');
    END IF;

    IF NOT COALESCE(v_coupon_active, false) THEN
      RETURN jsonb_build_object('success', false, 'message', 'هذا الكوبون غير نشط حالياً.');
    END IF;

    -- Check expiry date
    IF v_expiry_date IS NOT NULL AND v_expiry_date < NOW() THEN
      RETURN jsonb_build_object('success', false, 'message', 'هذا الكوبون انتهت صلاحيته.');
    END IF;

    -- Check use limits
    IF COALESCE(v_current_uses, 0) >= COALESCE(v_max_uses, 999999) THEN
      RETURN jsonb_build_object('success', false, 'message', 'لقد تم استنفاد الحد الأقصى لاستخدام هذا الكوبون.');
    END IF;

    -- Check course restriction
    IF v_coupon_course_id IS NOT NULL AND v_coupon_course_id <> v_course_uuid THEN
      RETURN jsonb_build_object('success', false, 'message', 'هذا الكوبون غير مخصص لهذا الكورس.');
    END IF;

    -- Check if student is banned from this coupon
    IF v_banned_students IS NOT NULL AND p_user_id::TEXT = ANY(v_banned_students) THEN
      RETURN jsonb_build_object('success', false, 'message', 'غير مسموح لك باستخدام هذا الكوبون.');
    END IF;

    -- Apply discount based on type (percent vs fixed)
    IF v_coupon_type = 'fixed' AND v_coupon_value IS NOT NULL THEN
      v_final_price := GREATEST(0.0, v_final_price - v_coupon_value);
    ELSIF v_coupon_type = 'percent' AND v_coupon_value IS NOT NULL THEN
      v_final_price := GREATEST(0.0, v_final_price * (1.0 - (v_coupon_value / 100.0)));
    ELSIF v_discount_percent IS NOT NULL THEN
      -- Fallback to old discount_percent column
      v_final_price := GREATEST(0.0, v_final_price * (1.0 - (v_discount_percent / 100.0)));
    END IF;
  END IF;

  -- 5. Check if student has enough balance
  IF v_student_balance < v_final_price THEN
    RETURN jsonb_build_object('success', false, 'message', 'رصيدك غير كافٍ لشراء هذا الكورس.');
  END IF;

  -- 6. Increment coupon uses if coupon was used
  IF v_coupon_id IS NOT NULL THEN
    UPDATE coupons 
    SET current_uses = COALESCE(current_uses, 0) + 1 
    WHERE id = v_coupon_id;
  END IF;

  -- 7. Perform atomic balance deduction and credit updates
  UPDATE profiles 
  SET 
    balance = balance - v_final_price,
    enrolled_courses = array_append(COALESCE(enrolled_courses, ARRAY[]::TEXT[]), p_course_id)
  WHERE id = v_user_uuid;

  -- Calculate financial split (Platform fee vs Teacher Net)
  -- 10% Platform fee, 90% Teacher net
  v_platform_fee := v_final_price * 0.10;
  v_teacher_net := v_final_price - v_platform_fee;

  -- Credit teacher balance if course has a valid teacher
  IF v_teacher_id IS NOT NULL THEN
    UPDATE profiles
    SET balance = balance + v_teacher_net
    WHERE id = v_teacher_id;
  END IF;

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
