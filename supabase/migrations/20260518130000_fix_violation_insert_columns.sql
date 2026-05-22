-- Fix violations table column insert mismatch in report_violation_auto_ban function
-- Created on 2026-05-18T14:46:00Z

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

  -- Strict Security Check: Regular students can only report violations for themselves!
  IF current_user IN ('anon', 'authenticated') THEN
    IF auth.uid() <> v_user_uuid AND COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RETURN jsonb_build_object('success', false, 'message', 'غير مصرح لك بتسجيل مخالفة لحساب مستخدم آخر.');
    END IF;
  END IF;

  -- Corrected to use the real 'reason' and 'student_name' columns on the 'violations' table
  INSERT INTO violations (user_id, student_name, reason, is_cleared, created_at)
  VALUES (v_user_uuid, p_user_name, 'محاولة غش وتخطي أمان: ' || p_type, false, NOW());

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
