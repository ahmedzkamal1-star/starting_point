-- Final security sweep to restrict student actions (daily rewards, wishlist) to their own accounts
-- Created on 2026-05-18T14:35:00Z

-- 1. [RPC 7] CLAIM DAILY REWARD (Security patch to restrict to self or admin)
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

  -- Security Check: Regular students can only claim daily rewards for themselves
  IF current_user IN ('anon', 'authenticated') THEN
    IF auth.uid() <> v_student_uuid AND COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RETURN jsonb_build_object('success', false, 'message', 'غير مصرح لك بطلب المكافأة اليومية لحساب آخر.');
    END IF;
  END IF;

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


-- 2. [RPC 9] REMOVE FROM WISHLIST (Security patch to restrict to self or admin)
CREATE OR REPLACE FUNCTION remove_from_wishlist(
  p_user_id TEXT,
  p_course_id TEXT
) RETURNS VOID AS $$
DECLARE
  v_user_uuid UUID;
BEGIN
  v_user_uuid := p_user_id::UUID;
  
  -- Security Check: Regular students can only modify their own wishlist
  IF current_user IN ('anon', 'authenticated') THEN
    IF auth.uid() <> v_user_uuid AND COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RAISE EXCEPTION 'Security Breach: Unauthorized wishlist modification.';
    END IF;
  END IF;

  UPDATE profiles 
  SET wishlist = array_remove(wishlist, p_course_id) 
  WHERE id = v_user_uuid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. [RPC 10] ADD TO WISHLIST (Security patch to restrict to self or admin)
CREATE OR REPLACE FUNCTION add_to_wishlist(
  p_user_id TEXT,
  p_course_id TEXT
) RETURNS VOID AS $$
DECLARE
  v_user_uuid UUID;
  v_wishlist TEXT[];
BEGIN
  v_user_uuid := p_user_id::UUID;

  -- Security Check: Regular students can only modify their own wishlist
  IF current_user IN ('anon', 'authenticated') THEN
    IF auth.uid() <> v_user_uuid AND COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RAISE EXCEPTION 'Security Breach: Unauthorized wishlist modification.';
    END IF;
  END IF;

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
