-- Comprehensive security hardening for administrative and progress RPC functions
-- Created on 2026-05-18T14:40:00Z

-- 1. [RPC 13] SAFE LESSON COMPLETION (Add ownership check)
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
  -- Security check: Regular students can only mark their own lessons complete
  IF current_user IN ('anon', 'authenticated') THEN
    IF auth.uid() <> p_user_id AND COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RETURN jsonb_build_object('success', false, 'message', 'غير مصرح لك بتحديث تقدم درس لحساب آخر.');
    END IF;
  END IF;

  SELECT enrolled_courses, completed_items INTO v_enrolled_courses, v_completed_items
  FROM profiles WHERE id = p_user_id
  FOR UPDATE;

  v_is_enrolled := (p_course_id = ANY(v_enrolled_courses));

  IF NOT v_is_enrolled THEN
    RETURN jsonb_build_object('success', false, 'message', 'الطالب غير مشترك في هذا الكورس.');
  END IF;

  IF (v_item_key = ANY(v_completed_items)) THEN
    RETURN jsonb_build_object('success', true, 'message', 'تم إكمال هذا الدرس مسبقاً.');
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


-- 2. [RPC 14] ATOMIC BAN (Add strict admin check)
CREATE OR REPLACE FUNCTION ban_user_v1(
  p_user_id UUID,
  p_community_id UUID DEFAULT NULL,
  p_reason TEXT DEFAULT 'حظر بواسطة الأدمن',
  p_duration_hours INT DEFAULT 1
) RETURNS VOID AS $$
DECLARE
  v_expires_at TIMESTAMPTZ;
BEGIN
  -- Security Check: Only admins are allowed to ban users!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Unauthorized ban execution!';
  END IF;

  v_expires_at := now() + (p_duration_hours || ' hours')::INTERVAL;

  INSERT INTO bans (user_id, community_id, reason, banned_by, banned_at, expires_at, is_active)
  VALUES (p_user_id, p_community_id, p_reason, auth.uid(), now(), v_expires_at, true);

  UPDATE profiles 
  SET is_frozen = true, banned_until = v_expires_at 
  WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. [RPC 15] ATOMIC UNBAN (Add strict admin check)
CREATE OR REPLACE FUNCTION unban_user_v1(p_ban_id UUID, p_user_id UUID)
RETURNS VOID AS $$
BEGIN
  -- Security Check: Only admins are allowed to unban users!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Unauthorized unban execution!';
  END IF;

  UPDATE bans SET is_active = false WHERE id = p_ban_id AND user_id = p_user_id;
  
  UPDATE profiles SET is_frozen = false, banned_until = NULL WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 4. [RPC 16] GENERATE CHARGE CODE (Add strict admin check to prevent money printing)
CREATE OR REPLACE FUNCTION generate_charge_code_v1(
  p_amount NUMERIC
) RETURNS JSONB AS $$
DECLARE
  v_code TEXT;
  v_chars TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_random_str TEXT := '';
  i INT;
BEGIN
  -- Security Check: Only admins are allowed to generate charge codes!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Only admins can generate charge codes!';
  END IF;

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


-- 5. [RPC 17] APPROVE RECHARGE REQUEST (Add strict admin check)
CREATE OR REPLACE FUNCTION approve_recharge_v1(
  p_request_id UUID
) RETURNS JSONB AS $$
DECLARE
  v_request RECORD;
  v_student_name TEXT;
BEGIN
  -- Security Check: Only admins are allowed to approve recharge requests!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Only admins can approve recharge requests!';
  END IF;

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


-- 6. [RPC 18] GET FINANCIAL STATS (Add strict admin check to prevent data leakage)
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
  -- Security Check: Only admins are allowed to view financial stats of the platform!
  IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
    RAISE EXCEPTION 'Security Breach: Unauthorized execution of get_financial_stats!';
  END IF;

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
