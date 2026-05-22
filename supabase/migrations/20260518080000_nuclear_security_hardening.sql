-- Nuclear-level security hardening for administrative and enrollment RPC functions
-- Created on 2026-05-18T14:25:00Z

-- 1. [RPC 5] PROCESS RECHARGE (Patch to add strict admin check)
CREATE OR REPLACE FUNCTION process_recharge_v1(
  p_request_id TEXT,
  p_user_id TEXT,
  p_amount NUMERIC,
  p_action TEXT
) RETURNS VOID AS $$
DECLARE
  v_request_uuid UUID;
  v_user_uuid UUID;
  v_student_name TEXT;
BEGIN
  -- Strict security check: Only admins are authorized to process/approve recharge requests!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Unauthorized execution of process_recharge_v1. Only admins are permitted!';
  END IF;

  v_request_uuid := p_request_id::UUID;
  v_user_uuid := p_user_id::UUID;

  IF p_action = 'approve' THEN
    SELECT name INTO v_student_name FROM profiles WHERE id = v_user_uuid FOR UPDATE;

    UPDATE recharge_requests 
    SET status = 'approved', processed_at = NOW()
    WHERE id = v_request_uuid;

    UPDATE profiles 
    SET balance = balance + p_amount 
    WHERE id = v_user_uuid;

    INSERT INTO transactions (
      user_id, student_name, amount, description, type, item_id, item_name, timestamp
    ) VALUES (
      v_user_uuid, COALESCE(v_student_name, 'طالب'), p_amount, 
      'شحن رصيد محفظة - موافقة يدوية', 'recharge', 'wallet', 'شحن رصيد', NOW()
    );
  ELSE
    UPDATE recharge_requests 
    SET status = 'rejected', processed_at = NOW()
    WHERE id = v_request_uuid;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 2. [RPC 11] VALIDATE DISCOUNT CODE (Fix columns mismatch 'type' and 'value')
CREATE OR REPLACE FUNCTION validate_discount_code(
  p_code TEXT,
  p_course_id TEXT,
  p_user_id TEXT DEFAULT NULL
) RETURNS JSONB AS $$
DECLARE
  v_course_uuid UUID;
  v_coupon RECORD;
BEGIN
  v_course_uuid := p_course_id::UUID;

  SELECT * INTO v_coupon 
  FROM coupons 
  WHERE UPPER(code) = UPPER(TRIM(p_code)) 
    AND is_active = true 
    AND (course_id = v_course_uuid OR course_id IS NULL)
    AND (expiry_date IS NULL OR expiry_date > NOW());

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الكود غير صالح أو منتهي الصلاحية.');
  END IF;

  -- Corrected to return v_coupon.type and v_coupon.value which are the actual columns in coupons table
  RETURN jsonb_build_object(
    'success', true,
    'discount_type', v_coupon.type,
    'discount_value', v_coupon.value,
    'message', 'تم تطبيق الكود بنجاح!'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. [RPC 12] SAFE ENROLL STUDENT WITH REWARDS (Patch to prevent bypass of paid courses)
CREATE OR REPLACE FUNCTION safe_enroll_student(
  p_user_id UUID,
  p_course_id TEXT,
  p_is_paid BOOLEAN DEFAULT FALSE,
  p_order_id TEXT DEFAULT NULL
) RETURNS JSONB AS $$
DECLARE
  v_enrolled_courses TEXT[];
  v_already_enrolled BOOLEAN;
  v_points_to_add INT;
  v_course_is_free BOOLEAN;
  v_course_price NUMERIC;
  v_course_uuid UUID;
BEGIN
  v_course_uuid := p_course_id::UUID;

  -- 1. Fetch course payment details
  SELECT COALESCE(is_free, false), COALESCE(price, 0.0) 
  INTO v_course_is_free, v_course_price
  FROM courses
  WHERE id = v_course_uuid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الكورس المطلوب غير موجود.');
  END IF;

  -- 2. Strict Security check: If the course is paid, block direct client enrollment unless they are an admin
  -- webhooks/superusers bypass this because current_user = 'postgres' (not in 'anon' or 'authenticated')
  IF NOT v_course_is_free AND v_course_price > 0.0 THEN
    IF current_user IN ('anon', 'authenticated') THEN
      IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
        RETURN jsonb_build_object('success', false, 'message', 'غير مصرح لك بالاشتراك المجاني في هذا الكورس المدفوع!');
      END IF;
    END IF;
  END IF;

  -- 3. Fetch current student enrolled courses (With row locking)
  SELECT enrolled_courses INTO v_enrolled_courses 
  FROM profiles WHERE id = p_user_id
  FOR UPDATE; 
  
  v_already_enrolled := (p_course_id = ANY(v_enrolled_courses));
  
  IF v_already_enrolled THEN
    RETURN jsonb_build_object('success', true, 'message', 'أنت مشترك بالفعل في هذا الكورس! 🎉', 'new_enrollment', false);
  END IF;

  -- 4. Enroll student
  UPDATE profiles 
  SET enrolled_courses = array_append(enrolled_courses, p_course_id)
  WHERE id = p_user_id;

  -- 5. Credit reward points
  v_points_to_add := CASE WHEN p_is_paid THEN floor(random() * 50 + 1)::INT ELSE floor(random() * 15 + 1)::INT END;
  
  UPDATE profiles 
  SET points = COALESCE(points, 0) + v_points_to_add,
      total_points = COALESCE(total_points, 0) + v_points_to_add
  WHERE id = p_user_id;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (p_user_id, v_points_to_add, 'مكافأة الالتحاق بكورس ' || p_course_id, NOW());

  RETURN jsonb_build_object(
    'success', true, 
    'message', 'تم الاشتراك في الكورس بنجاح! 🎉',
    'new_enrollment', true,
    'points_added', v_points_to_add
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
