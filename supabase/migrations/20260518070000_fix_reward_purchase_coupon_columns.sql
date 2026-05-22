-- Fix coupons table column names used in process_reward_purchase_v1 function
-- Created on 2026-05-18T14:20:00Z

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
  -- 1. Fetch student points details (With row-level locking)
  SELECT points INTO v_student_points 
  FROM profiles WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'الملف الشخصي غير موجود.');
  END IF;

  -- 2. Check points sufficiency
  IF v_student_points < p_cost THEN
    RETURN jsonb_build_object('success', false, 'message', 'نقاطك غير كافية لشراء هذه المكافأة.');
  END IF;

  v_points_left := v_student_points - p_cost;
  
  -- 3. Atomic points deduction
  UPDATE profiles 
  SET points = v_points_left 
  WHERE id = p_user_id;

  INSERT INTO points_log (user_id, amount, description, created_at)
  VALUES (p_user_id, -p_cost, 'شراء مكافأة (' || p_reward_type || '): ' || p_description, NOW());

  -- 4. Automatically generate a real coupon in the database if a coupon is purchased
  IF p_reward_type = 'coupon' THEN
    -- Generate code: 1PX-REWARD-XXXX
    v_coupon_code := '1PX-REWARD-';
    FOR i IN 1..4 LOOP
      v_coupon_code := v_coupon_code || substr(v_chars, floor(random() * length(v_chars) + 1)::INT, 1);
    END LOOP;

    -- Corrected insert statement using the right columns: 'type', 'value', and 'discount_percent'
    INSERT INTO coupons (code, type, value, discount_percent, is_active, created_at)
    VALUES (v_coupon_code, 'percent', 20.0, 20.0, true, NOW()); -- default 20% discount coupon
    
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
