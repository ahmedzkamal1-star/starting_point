-- RLS Policy Nuclear Hardening Migration
-- Target: Fix wide-open policies (using_expression = true) on sensitive tables
-- Created on 2026-05-18T14:50:00Z

-- 1. Hardening COURSES Table (Remove anonymous WRITE/DELETE access!)
DROP POLICY IF EXISTS "Allow All" ON public.courses;
DROP POLICY IF EXISTS "Allow anon delete courses" ON public.courses;
DROP POLICY IF EXISTS "Allow anon insert courses" ON public.courses;
DROP POLICY IF EXISTS "Allow anon read courses" ON public.courses;

-- Ensure we have a clean select policy for everyone to read courses
DROP POLICY IF EXISTS "Anyone can read courses" ON public.courses;
CREATE POLICY "Anyone can read courses" ON public.courses
  FOR SELECT USING (true);

-- Ensure only admins/teachers can manage courses
DROP POLICY IF EXISTS "Admins have full access to courses" ON public.courses;
CREATE POLICY "Admins have full access to courses" ON public.courses
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher'))
  );


-- 2. Hardening CHARGE CODES Table (Remove student SELECT/UPDATE access!)
DROP POLICY IF EXISTS "students_read_codes" ON public.charge_codes;
DROP POLICY IF EXISTS "Student can see un-used code" ON public.charge_codes;
DROP POLICY IF EXISTS "students_use_codes" ON public.charge_codes;


-- 3. Hardening DIRECT CHATS Table (Remove global bypass!)
DROP POLICY IF EXISTS "direct_policy" ON public.direct_chats;


-- 4. Hardening RECHARGE REQUESTS Table (Remove anonymous read access!)
DROP POLICY IF EXISTS "Allow anon read requests" ON public.recharge_requests;


-- 5. Hardening VIOLATIONS Table (Remove anonymous update/view/insert access!)
DROP POLICY IF EXISTS "Allow admin update violations" ON public.violations;
DROP POLICY IF EXISTS "Allow admin view violations" ON public.violations;
DROP POLICY IF EXISTS "Allow insert violations" ON public.violations;


-- 6. Hardening MY COUPONS Table (Remove public global bypass!)
DROP POLICY IF EXISTS "Admins access" ON public.my_coupons;
DROP POLICY IF EXISTS "Admins have full access to my_coupons" ON public.my_coupons;

-- Add a secure admin policy for my_coupons
DROP POLICY IF EXISTS "Admins secure access on my_coupons" ON public.my_coupons;
CREATE POLICY "Admins secure access on my_coupons" ON public.my_coupons
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- 7. Hardening COUPONS Table (Remove public list of all active coupons)
DROP POLICY IF EXISTS "Student can see active coupon" ON public.coupons;
DROP POLICY IF EXISTS "coupons_admin_access" ON public.coupons;
DROP POLICY IF EXISTS "coupons_admin_policy" ON public.coupons;

-- Replace with secure role-based admin check instead of hardcoded emails
DROP POLICY IF EXISTS "Admins secure access on coupons" ON public.coupons;
CREATE POLICY "Admins secure access on coupons" ON public.coupons
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );
