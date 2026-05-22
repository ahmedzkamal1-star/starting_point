-- Secure increment_balance function to prevent unauthorized public execution
-- Created on 2026-05-18T14:30:00Z

CREATE OR REPLACE FUNCTION increment_balance(
  p_user_id UUID,
  p_amount NUMERIC
) RETURNS VOID AS $$
BEGIN
  -- Strict security check: Block client-side direct calls unless they are from an admin
  IF current_user IN ('anon', 'authenticated') THEN
    IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
      RAISE EXCEPTION 'Security Breach: Direct execution of increment_balance is strictly prohibited!';
    END IF;
  END IF;

  -- تحديث الرصيد في جدول profiles (لو الرصيد كان null هيعتبره صفر ويزود عليه)
  UPDATE profiles
  SET balance = COALESCE(balance, 0) + p_amount
  WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
