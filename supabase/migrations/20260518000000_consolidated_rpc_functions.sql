-- 🛡️ ONE PIXEL — FINAL CONSOLIDATED SECURE DATABASE RPC FUNCTIONS
-- Migration created on 2026-05-18T00:00:00Z
-- Consolidates all RPC functions required by the Flutter mobile & desktop platforms to prevent clean deploy errors.

-- 1. Create tables if they do not exist to ensure complete schema synchronization
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT,
  email TEXT,
  role TEXT DEFAULT 'student',
  stage TEXT,
  year TEXT,
  subject TEXT,
  is_approved BOOLEAN DEFAULT false,
  is_frozen BOOLEAN DEFAULT false,
  banned_until TIMESTAMPTZ,
  points INT DEFAULT 0,
  total_points INT DEFAULT 0,
  balance NUMERIC DEFAULT 0.0,
  enrolled_courses TEXT[] DEFAULT ARRAY[]::TEXT[],
  completed_items TEXT[] DEFAULT ARRAY[]::TEXT[],
  wishlist TEXT[] DEFAULT ARRAY[]::TEXT[],
  device_id TEXT,
  photo_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  student_name TEXT,
  teacher_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  teacher_name TEXT,
  amount NUMERIC DEFAULT 0.0,
  platform_fee NUMERIC DEFAULT 0.0,
  teacher_net NUMERIC DEFAULT 0.0,
  description TEXT,
  type TEXT,
  item_id TEXT,
  item_name TEXT,
  course_name TEXT,
  status TEXT DEFAULT 'completed',
  timestamp TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS recharge_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  user_name TEXT,
  amount NUMERIC DEFAULT 0.0,
  status TEXT DEFAULT 'pending',
  receipt_url TEXT,
  transaction_id TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  processed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS coupons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT UNIQUE,
  discount_value NUMERIC DEFAULT 0.0,
  discount_type TEXT DEFAULT 'fixed',
  point_cost INT,
  is_active BOOLEAN DEFAULT true,
  course_id UUID,
  expiry_date TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS charge_codes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT UNIQUE,
  amount NUMERIC DEFAULT 0.0,
  is_used BOOLEAN DEFAULT false,
  used_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS bans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  community_id UUID,
  reason TEXT DEFAULT 'حظر بواسطة الأدمن',
  banned_by UUID,
  banned_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ,
  is_active BOOLEAN DEFAULT true
);

CREATE TABLE IF NOT EXISTS violations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  community_id UUID,
  violation_type TEXT,
  message TEXT,
  is_cleared BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS points_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  amount INT DEFAULT 0,
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS daily_rewards_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  claimed_at TIMESTAMPTZ DEFAULT NOW(),
  streak_day INT DEFAULT 1
);

-- =========================================================================
-- 2. Clean Drop Conflicting Remote Functions to Prevent Return Type Errors
-- =========================================================================

DROP FUNCTION IF EXISTS atomic_recharge_v1(UUID, NUMERIC, TEXT, UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS atomic_recharge_v1(TEXT, NUMERIC, TEXT, TEXT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS process_withdrawal_v1(UUID, UUID, NUMERIC) CASCADE;
DROP FUNCTION IF EXISTS process_withdrawal_v1(TEXT, TEXT, NUMERIC) CASCADE;
DROP FUNCTION IF EXISTS process_withdrawal_v1(UUID, UUID, DOUBLE PRECISION) CASCADE;
DROP FUNCTION IF EXISTS process_withdrawal_v1(TEXT, TEXT, DOUBLE PRECISION) CASCADE;

DROP FUNCTION IF EXISTS redeem_charge_code(TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS redeem_charge_code(TEXT, UUID) CASCADE;

DROP FUNCTION IF EXISTS process_reward_purchase_v1(UUID, TEXT, TEXT, INT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS process_reward_purchase_v1(TEXT, TEXT, TEXT, INT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS process_recharge_v1(TEXT, TEXT, NUMERIC, TEXT) CASCADE;
DROP FUNCTION IF EXISTS process_recharge_v1(UUID, UUID, NUMERIC, TEXT) CASCADE;

DROP FUNCTION IF EXISTS get_teacher_total_earnings(UUID) CASCADE;
DROP FUNCTION IF EXISTS get_teacher_total_earnings(TEXT) CASCADE;

DROP FUNCTION IF EXISTS claim_daily_reward(TEXT) CASCADE;
DROP FUNCTION IF EXISTS claim_daily_reward(UUID) CASCADE;

DROP FUNCTION IF EXISTS report_violation_auto_ban(TEXT, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS report_violation_auto_ban(UUID, TEXT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS remove_from_wishlist(TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS remove_from_wishlist(UUID, TEXT) CASCADE;

DROP FUNCTION IF EXISTS add_to_wishlist(TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS add_to_wishlist(UUID, TEXT) CASCADE;

DROP FUNCTION IF EXISTS validate_discount_code(TEXT, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS validate_discount_code(TEXT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS safe_enroll_student(UUID, TEXT, BOOLEAN, TEXT) CASCADE;
DROP FUNCTION IF EXISTS safe_enroll_student(TEXT, TEXT, BOOLEAN, TEXT) CASCADE;

DROP FUNCTION IF EXISTS safe_mark_lesson_complete(UUID, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS safe_mark_lesson_complete(TEXT, TEXT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS ban_user_v1(UUID, UUID, TEXT, INT) CASCADE;
DROP FUNCTION IF EXISTS ban_user_v1(TEXT, TEXT, TEXT, INT) CASCADE;

DROP FUNCTION IF EXISTS unban_user_v1(UUID, UUID) CASCADE;
DROP FUNCTION IF EXISTS unban_user_v1(TEXT, TEXT) CASCADE;

DROP FUNCTION IF EXISTS generate_charge_code_v1(NUMERIC) CASCADE;

DROP FUNCTION IF EXISTS approve_recharge_v1(UUID) CASCADE;
DROP FUNCTION IF EXISTS approve_recharge_v1(TEXT) CASCADE;

DROP FUNCTION IF EXISTS get_financial_stats() CASCADE;

DROP FUNCTION IF EXISTS search_courses_v1(TEXT, BOOLEAN, INT, INT) CASCADE;

-- =========================================================================
-- 3. Define secure database RPC functions
-- =========================================================================

-- 🛡️ [RPC 1] ATOMIC RECHARGE
CREATE OR REPLACE FUNCTION atomic_recharge_v1(
  p_user_id UUID,
  p_amount NUMERIC,
  p_description TEXT,
  p_admin_id UUID,
  p_admin_name TEXT
) RETURNS VOID AS $$
DECLARE
  v_student_name TEXT;
BEGIN
  IF p_amount <= 0 THEN
    RAISE EXCEPTION 'المبلغ يجب أن يكون أكبر من صفر لعملية الشحن';
  END IF;

  SELECT name INTO v_student_name 
  FROM profiles WHERE id = p_user_id 
  FOR UPDATE;

  UPDATE profiles 
  SET balance = balance + p_amount 
  WHERE id = p_user_id;

  INSERT INTO transactions (
    user_id, student_name, teacher_id, teacher_name, 
    item_id, item_name, amount, type, status, timestamp
  ) VALUES (
    p_user_id, COALESCE(v_student_name, 'طالب'), p_admin_id, p_admin_name,
    'wallet', p_description, p_amount, 'recharge', 'completed', NOW()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 2] PROCESS WITHDRAWAL (Atomic Payout)
CREATE OR REPLACE FUNCTION process_withdrawal_v1(
  p_request_id UUID,
  p_teacher_id UUID,
  p_amount NUMERIC
) RETURNS VOID AS $$
DECLARE
  v_teacher_name TEXT;
BEGIN
  SELECT name INTO v_teacher_name FROM profiles WHERE id = p_teacher_id FOR UPDATE;

  UPDATE profiles 
  SET balance = balance - p_amount 
  WHERE id = p_teacher_id AND balance >= p_amount;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'رصيد غير كافٍ لإتمام عملية السحب';
  END IF;

  UPDATE recharge_requests 
  SET status = 'approved', processed_at = NOW()
  WHERE id = p_request_id;

  INSERT INTO transactions (
    user_id, student_name, teacher_id, teacher_name, 
    item_id, item_name, amount, type, status, timestamp
  ) VALUES (
    p_teacher_id, 'استلام أرباح', p_teacher_id, 'سحب محفظة',
    'payout', 'سحب رصيد محفظة المدرس', -p_amount, 'payout', 'completed', NOW()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 3] REDEEM CHARGE CODE
CREATE OR REPLACE FUNCTION redeem_charge_code(
  p_code TEXT,
  p_user_id TEXT
) RETURNS JSONB AS $$
DECLARE
  v_user_uuid UUID;
  v_code_record RECORD;
  v_student_name TEXT;
BEGIN
  BEGIN
    v_user_uuid := p_user_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف المستخدم غير صالح.');
  END;

  SELECT * INTO v_code_record 
  FROM charge_codes 
  WHERE UPPER(code) = UPPER(p_code)
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الكود غير صالح أو غير موجود.');
  END IF;

  IF v_code_record.is_used = true THEN
    RETURN jsonb_build_object('success', false, 'message', 'عذراً، هذا الكود تم استخدامه بالفعل.');
  END IF;

  SELECT name INTO v_student_name 
  FROM profiles WHERE id = v_user_uuid 
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'لم يتم العثور على الملف الشخصي للطالب.');
  END IF;

  UPDATE charge_codes 
  SET is_used = true, used_by = v_user_uuid, used_at = NOW()
  WHERE id = v_code_record.id;

  UPDATE profiles 
  SET balance = balance + v_code_record.amount 
  WHERE id = v_user_uuid;

  INSERT INTO transactions (
    user_id, student_name, amount, description, type, item_id, item_name, timestamp
  ) VALUES (
    v_user_uuid, COALESCE(v_student_name, 'طالب'), v_code_record.amount, 
    'شحن محفظة عبر كود: ' || p_code, 'recharge', 'wallet', 'كود شحن رصيد', NOW()
  );

  RETURN jsonb_build_object(
    'success', true, 
    'amount', v_code_record.amount, 
    'message', 'تم شحن المحفظة بنجاح بـ ' || v_code_record.amount || ' ج.م! ⚡'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 4] PROCESS REWARD PURCHASE
CREATE OR REPLACE FUNCTION process_reward_purchase_v1(
  p_user_id UUID,
  p_reward_id TEXT,
  p_reward_type TEXT,
  p_cost INT,
  p_description TEXT
) RETURNS JSONB AS $$
DECLARE
  v_student_points INT;
  v_points_left INT;
  v_coupon_code TEXT;
  v_chars TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  i INT;
BEGIN
  SELECT points INTO v_student_points 
  FROM profiles WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الملف الشخصي غير موجود.');
  END IF;

  IF v_student_points < p_cost THEN
    RETURN jsonb_build_object('success', false, 'message', 'نقاطك غير كافية لشراء هذه المكافأة.');
  END IF;

  v_points_left := v_student_points - p_cost;
  UPDATE profiles 
  SET points = v_points_left 
  WHERE id = p_user_id;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (p_user_id, -p_cost, 'شراء مكافأة (' || p_reward_type || '): ' || p_description, NOW());

  -- If coupon is purchased, automatically generate a real coupon in the database
  IF p_reward_type = 'coupon' THEN
    -- Generate code: 1PX-REWARD-XXXX
    v_coupon_code := '1PX-REWARD-';
    FOR i IN 1..4 LOOP
      v_coupon_code := v_coupon_code || substr(v_chars, floor(random() * length(v_chars) + 1)::INT, 1);
    END LOOP;

    INSERT INTO coupons (code, discount_value, discount_type, is_active, created_at)
    VALUES (v_coupon_code, 20.0, 'percentage', true, NOW()); -- default 20% discount coupon
    
    RETURN jsonb_build_object(
      'success', true, 
      'message', 'تم الشراء بنجاح! كود الخصم الخاص بك هو: ' || v_coupon_code || ' 🎁',
      'points_left', v_points_left
    );
  END IF;

  RETURN jsonb_build_object(
    'success', true, 
    'message', 'تم شراء المكافأة بنجاح! 🎉',
    'points_left', v_points_left
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 5] PROCESS RECHARGE (Manual approval/rejection)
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

-- 🛡️ [RPC 6] GET TEACHER TOTAL EARNINGS
CREATE OR REPLACE FUNCTION get_teacher_total_earnings(p_teacher_id UUID)
RETURNS DOUBLE PRECISION AS $$
DECLARE
  v_total NUMERIC;
BEGIN
  SELECT COALESCE(SUM(teacher_net), 0.0) INTO v_total 
  FROM transactions 
  WHERE teacher_id = p_teacher_id OR (type = 'purchase' AND teacher_id = p_teacher_id);
  
  RETURN v_total::DOUBLE PRECISION;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 7] CLAIM DAILY REWARD
CREATE OR REPLACE FUNCTION claim_daily_reward(p_student_id TEXT)
RETURNS JSONB AS $$
DECLARE
  v_student_uuid UUID;
  v_last_claim TIMESTAMPTZ;
  v_streak INT := 1;
  v_points_earned INT := 5;
  v_message TEXT;
  v_current_points INT;
  v_total_points INT;
BEGIN
  BEGIN
    v_student_uuid := p_student_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف الطالب غير صالح.');
  END;

  SELECT points, total_points INTO v_current_points, v_total_points 
  FROM profiles WHERE id = v_student_uuid
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الملف الشخصي للطالب غير موجود.');
  END IF;

  SELECT claimed_at, streak_day INTO v_last_claim, v_streak 
  FROM daily_rewards_log 
  WHERE student_id = v_student_uuid 
  ORDER BY claimed_at DESC 
  LIMIT 1;

  IF FOUND THEN
    IF v_last_claim::DATE = NOW()::DATE THEN
      RETURN jsonb_build_object('success', false, 'message', 'لقد حصلت على مكافأتك اليومية بالفعل اليوم. عد غداً! 😊');
    ELSIF v_last_claim::DATE = (NOW() - INTERVAL '1 day')::DATE THEN
      v_streak := v_streak + 1;
    ELSE
      v_streak := 1;
    END IF;
  ELSE
    v_streak := 1;
  END IF;

  IF v_streak % 30 = 0 THEN
    v_points_earned := 50;
    v_message := 'إنجاز أسطوري! 🌟 أكملت 30 يوماً متتالياً وحصلت على 50 نقطة!';
  ELSIF v_streak % 7 = 0 THEN
    v_points_earned := 20;
    v_message := 'رائع جداً! 🎉 أكملت أسبوعاً متتالياً وحصلت على 20 نقطة!';
  ELSE
    v_points_earned := 5 + (v_streak % 5);
    v_message := 'تم استلام مكافأتك اليومية بنجاح! 🔥 حصلت على ' || v_points_earned || ' نقطة.';
  END IF;

  INSERT INTO daily_rewards_log (student_id, claimed_at, streak_day)
  VALUES (v_student_uuid, NOW(), v_streak);

  UPDATE profiles 
  SET points = COALESCE(points, 0) + v_points_earned,
      total_points = COALESCE(total_points, 0) + v_points_earned
  WHERE id = v_student_uuid;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (v_student_uuid, v_points_earned, 'مكافأة الحضور اليومي - اليوم المتتالي: ' || v_streak, NOW());

  RETURN jsonb_build_object(
    'success', true,
    'points_earned', v_points_earned,
    'current_streak', v_streak,
    'message', v_message
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 8] AUTO BAN VIOLATION REPORTING
CREATE OR REPLACE FUNCTION report_violation_auto_ban(
  p_user_id TEXT,
  p_type TEXT,
  p_user_name TEXT
) RETURNS JSONB AS $$
DECLARE
  v_user_uuid UUID;
  v_violation_count INT;
  v_was_banned BOOLEAN := false;
  v_expires_at TIMESTAMPTZ;
BEGIN
  BEGIN
    v_user_uuid := p_user_id::UUID;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'معرف المستخدم غير صالح.');
  END;

  INSERT INTO violations (user_id, violation_type, message, is_cleared, created_at)
  VALUES (v_user_uuid, p_type, 'محاولة غش وتخطي أمان: ' || p_type, false, NOW());

  SELECT COUNT(*) INTO v_violation_count 
  FROM violations 
  WHERE user_id = v_user_uuid AND is_cleared = false;

  IF v_violation_count >= 3 THEN
    v_expires_at := NOW() + INTERVAL '30 days';
    
    INSERT INTO bans (user_id, reason, banned_by, banned_at, expires_at, is_active)
    VALUES (v_user_uuid, 'حظر تلقائي بسبب تجاوز حد المخالفات المسموح بها (3 مخالفات غش)', NULL, NOW(), v_expires_at, true);

    UPDATE profiles 
    SET is_frozen = true, banned_until = v_expires_at 
    WHERE id = v_user_uuid;

    v_was_banned := true;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'violation_count', v_violation_count,
    'banned', v_was_banned
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 9] REMOVE FROM WISHLIST
CREATE OR REPLACE FUNCTION remove_from_wishlist(
  p_user_id TEXT,
  p_course_id TEXT
) RETURNS VOID AS $$
DECLARE
  v_user_uuid UUID;
BEGIN
  v_user_uuid := p_user_id::UUID;
  
  UPDATE profiles 
  SET wishlist = array_remove(wishlist, p_course_id) 
  WHERE id = v_user_uuid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 10] ADD TO WISHLIST
CREATE OR REPLACE FUNCTION add_to_wishlist(
  p_user_id TEXT,
  p_course_id TEXT
) RETURNS VOID AS $$
DECLARE
  v_user_uuid UUID;
  v_wishlist TEXT[];
BEGIN
  v_user_uuid := p_user_id::UUID;

  SELECT COALESCE(wishlist, ARRAY[]::TEXT[]) INTO v_wishlist 
  FROM profiles WHERE id = v_user_uuid
  FOR UPDATE;

  IF NOT (p_course_id = ANY(v_wishlist)) THEN
    UPDATE profiles 
    SET wishlist = array_append(wishlist, p_course_id) 
    WHERE id = v_user_uuid;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 11] VALIDATE DISCOUNT CODE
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

  RETURN jsonb_build_object(
    'success', true,
    'discount_type', v_coupon.discount_type,
    'discount_value', v_coupon.discount_value,
    'message', 'تم تطبيق الكود بنجاح!'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 12] SAFE ENROLL STUDENT WITH REWARDS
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
BEGIN
  SELECT enrolled_courses INTO v_enrolled_courses 
  FROM profiles WHERE id = p_user_id
  FOR UPDATE; 
  
  v_already_enrolled := (p_course_id = ANY(v_enrolled_courses));
  
  IF v_already_enrolled THEN
    RETURN jsonb_build_object('success', true, 'message', 'Already enrolled', 'new_enrollment', false);
  END IF;

  UPDATE profiles 
  SET enrolled_courses = array_append(enrolled_courses, p_course_id)
  WHERE id = p_user_id;

  v_points_to_add := CASE WHEN p_is_paid THEN floor(random() * 50 + 1)::INT ELSE floor(random() * 15 + 1)::INT END;
  
  UPDATE profiles 
  SET points = COALESCE(points, 0) + v_points_to_add,
      total_points = COALESCE(total_points, 0) + v_points_to_add
  WHERE id = p_user_id;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (p_user_id, v_points_to_add, 'مكافأة الالتحاق بكورس ' || p_course_id, NOW());

  RETURN jsonb_build_object(
    'success', true, 
    'message', 'Enrollment successful', 
    'new_enrollment', true,
    'points_earned', v_points_to_add
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 13] SAFE LESSON COMPLETION (Server-Side Verification)
CREATE OR REPLACE FUNCTION safe_mark_lesson_complete(
  p_user_id UUID,
  p_course_id TEXT,
  p_lesson_id TEXT
) RETURNS JSONB AS $$
DECLARE
  v_enrolled_courses TEXT[];
  v_completed_items TEXT[];
  v_is_enrolled BOOLEAN;
  v_item_key TEXT := p_course_id || '_' || p_lesson_id;
BEGIN
  SELECT enrolled_courses, completed_items INTO v_enrolled_courses, v_completed_items
  FROM profiles WHERE id = p_user_id
  FOR UPDATE;

  v_is_enrolled := (p_course_id = ANY(v_enrolled_courses));

  IF NOT v_is_enrolled THEN
    RETURN jsonb_build_object('success', false, 'message', 'User not enrolled in this course');
  END IF;

  IF (v_item_key = ANY(v_completed_items)) THEN
    RETURN jsonb_build_object('success', true, 'message', 'Already completed');
  END IF;

  UPDATE profiles 
  SET completed_items = array_append(completed_items, v_item_key),
      points = COALESCE(points, 0) + 5,
      total_points = COALESCE(total_points, 0) + 5
  WHERE id = p_user_id;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (p_user_id, 5, 'إكمال درس: ' || p_lesson_id, NOW());

  RETURN jsonb_build_object('success', true, 'points_earned', 5);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 14] ATOMIC BAN
CREATE OR REPLACE FUNCTION ban_user_v1(
  p_user_id UUID,
  p_community_id UUID DEFAULT NULL,
  p_reason TEXT DEFAULT 'حظر بواسطة الأدمن',
  p_duration_hours INT DEFAULT 1
) RETURNS VOID AS $$
DECLARE
  v_expires_at TIMESTAMPTZ;
BEGIN
  v_expires_at := now() + (p_duration_hours || ' hours')::INTERVAL;

  INSERT INTO bans (user_id, community_id, reason, banned_by, banned_at, expires_at, is_active)
  VALUES (p_user_id, p_community_id, p_reason, auth.uid(), now(), v_expires_at, true);

  UPDATE profiles 
  SET is_frozen = true, banned_until = v_expires_at 
  WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 15] ATOMIC UNBAN
CREATE OR REPLACE FUNCTION unban_user_v1(p_ban_id UUID, p_user_id UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE bans SET is_active = false WHERE id = p_ban_id AND user_id = p_user_id;
  
  UPDATE profiles SET is_frozen = false, banned_until = NULL WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 16] GENERATE CHARGE CODE
CREATE OR REPLACE FUNCTION generate_charge_code_v1(
  p_amount NUMERIC
) RETURNS JSONB AS $$
DECLARE
  v_code TEXT;
  v_chars TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_random_str TEXT := '';
  i INT;
BEGIN
  IF p_amount <= 0 THEN
    RETURN jsonb_build_object('success', false, 'message', 'المبلغ غير صالح.');
  END IF;

  FOR i IN 1..8 LOOP
    v_random_str := v_random_str || substr(v_chars, floor(random() * length(v_chars) + 1)::INT, 1);
  END LOOP;

  v_code := '1PX-' || v_random_str || '-' || (floor(random() * 900 + 100)::INT);

  INSERT INTO charge_codes (code, amount, is_used)
  VALUES (v_code, p_amount, false);

  RETURN jsonb_build_object(
    'success', true,
    'code', v_code,
    'message', 'تم إنشاء الكود بنجاح.'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 17] APPROVE RECHARGE REQUEST
CREATE OR REPLACE FUNCTION approve_recharge_v1(
  p_request_id UUID
) RETURNS JSONB AS $$
DECLARE
  v_request RECORD;
  v_student_name TEXT;
BEGIN
  SELECT * INTO v_request 
  FROM recharge_requests 
  WHERE id = p_request_id AND status = 'pending'
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'طلب الشحن غير موجود أو تمت معالجته بالفعل.');
  END IF;

  SELECT name INTO v_student_name 
  FROM profiles WHERE id = v_request.user_id 
  FOR UPDATE;

  UPDATE recharge_requests 
  SET status = 'approved', processed_at = NOW()
  WHERE id = p_request_id;

  UPDATE profiles 
  SET balance = balance + v_request.amount 
  WHERE id = v_request.user_id;

  INSERT INTO transactions (
    user_id, student_name, amount, description, type, item_id, item_name, timestamp
  ) VALUES (
    v_request.user_id, COALESCE(v_student_name, v_request.user_name, 'طالب'), v_request.amount, 
    'شحن رصيد محفظة - موافقة يدوية للإيصال', 'recharge', 'wallet', 'شحن رصيد', NOW()
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'تمت الموافقة على طلب الشحن وشحن رصيد الطالب بنجاح! ⚡'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 18] GET FINANCIAL STATS (Server-Side Aggregation)
CREATE OR REPLACE FUNCTION get_financial_stats()
RETURNS json AS $$
DECLARE
  v_overall_total NUMERIC := 0;
  v_platform_profit NUMERIC := 0;
  v_teacher_earnings NUMERIC := 0;
  v_transaction_count INT := 0;
  v_total_student_balances NUMERIC := 0;
  v_recent_transactions JSON;
BEGIN
  SELECT 
    COALESCE(SUM(amount), 0),
    COALESCE(SUM(platform_fee), 0),
    COALESCE(SUM(teacher_net), 0),
    COUNT(*)
  INTO 
    v_overall_total, v_platform_profit, v_teacher_earnings, v_transaction_count
  FROM transactions
  WHERE amount > 0;

  SELECT COALESCE(SUM(balance), 0)
  INTO v_total_student_balances
  FROM profiles;

  SELECT json_agg(t) INTO v_recent_transactions
  FROM (
    SELECT id, student_name, amount, platform_fee, teacher_net, description, type, timestamp::TEXT AS created_at
    FROM transactions 
    ORDER BY timestamp DESC 
    LIMIT 50
  ) t;

  RETURN json_build_object(
    'overallTotal', v_overall_total,
    'platformProfit', v_platform_profit,
    'teacherEarnings', v_teacher_earnings,
    'transactionCount', v_transaction_count,
    'totalStudentBalances', v_total_student_balances,
    'recentTransactions', COALESCE(v_recent_transactions, '[]'::json)
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 🛡️ [RPC 19] ADVANCED COURSE SEARCH
CREATE OR REPLACE FUNCTION search_courses_v1(
    p_search_query TEXT DEFAULT '',
    p_is_published BOOLEAN DEFAULT NULL,
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    title TEXT,
    description TEXT,
    cover_image_url TEXT,
    teacher_name TEXT,
    price DOUBLE PRECISION,
    is_published BOOLEAN,
    created_at TIMESTAMPTZ
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.title,
        c.description,
        c.cover_image_url,
        p.name AS teacher_name,
        (c.price)::DOUBLE PRECISION,
        c.is_published,
        c.created_at
    FROM courses c
    LEFT JOIN profiles p ON c.teacher_id = p.id
    WHERE 
        (
            p_search_query = '' OR 
            c.title ILIKE '%' || p_search_query || '%' OR 
            c.description ILIKE '%' || p_search_query || '%' OR 
            p.name ILIKE '%' || p_search_query || '%'
        )
        AND (p_is_published IS NULL OR c.is_published = p_is_published)
    ORDER BY c.created_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$ LANGUAGE plpgsql SECURITY INVOKER;

-- 🛡️ RLS CONFIGURATION FOR COMPLETE SECURITY
ALTER TABLE violations ENABLE ROW LEVEL SECURITY;
ALTER TABLE bans ENABLE ROW LEVEL SECURITY;
ALTER TABLE banned_words ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE charge_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE recharge_requests ENABLE ROW LEVEL SECURITY;

-- Admins full access on violations
DROP POLICY IF EXISTS "Admins full access on violations" ON violations;
CREATE POLICY "Admins full access on violations" ON violations
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Admins full access on bans
DROP POLICY IF EXISTS "Admins full access on bans" ON bans;
CREATE POLICY "Admins full access on bans" ON bans
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Admins full access on charge_codes
DROP POLICY IF EXISTS "Admins full access on charge_codes" ON charge_codes;
CREATE POLICY "Admins full access on charge_codes" ON charge_codes
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Admins full access on transactions
DROP POLICY IF EXISTS "Admins full access on transactions" ON transactions;
CREATE POLICY "Admins full access on transactions" ON transactions
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Teachers view own course transactions
DROP POLICY IF EXISTS "Teachers view own course transactions" ON transactions;
CREATE POLICY "Teachers view own course transactions" ON transactions
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM courses 
      WHERE courses.id::TEXT = transactions.item_id 
      AND courses.teacher_id = auth.uid()
    )
  );

-- Students view own transactions
DROP POLICY IF EXISTS "Students view own transactions" ON transactions;
CREATE POLICY "Students view own transactions" ON transactions
  FOR SELECT USING (
    auth.uid() = user_id
  );

-- Recharge requests RLS
DROP POLICY IF EXISTS "Admins full access on recharge_requests" ON recharge_requests;
CREATE POLICY "Admins full access on recharge_requests" ON recharge_requests
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

DROP POLICY IF EXISTS "Students can insert recharge requests" ON recharge_requests;
CREATE POLICY "Students can insert recharge requests" ON recharge_requests
  FOR INSERT WITH CHECK (
    auth.uid() = user_id
  );

DROP POLICY IF EXISTS "Students can view own recharge requests" ON recharge_requests;
CREATE POLICY "Students can view own recharge requests" ON recharge_requests
  FOR SELECT USING (
    auth.uid() = user_id
  );
