-- Hardening financial payout requests and quiz academic integrity
-- Created on 2026-05-18T14:55:00Z

-- =========================================================================
-- 1. HARDENING PAYOUT REQUESTS (Prevent Teachers from self-approving payments!)
-- =========================================================================
DROP POLICY IF EXISTS "Users can manage own requests" ON public.payout_requests;

-- Allow teachers to view their own payout requests
CREATE POLICY "Teachers can view own payout_requests" ON public.payout_requests
  FOR SELECT USING (auth.uid() = teacher_id);

-- Allow teachers to submit new payout requests (forced to pending status)
CREATE POLICY "Teachers can insert own payout_requests" ON public.payout_requests
  FOR INSERT WITH CHECK (
    auth.uid() = teacher_id 
    AND (status IS NULL OR status = 'pending')
  );

-- Allow teachers to update/delete their own payout requests ONLY if they are still pending
CREATE POLICY "Teachers can delete own pending payout_requests" ON public.payout_requests
  FOR DELETE USING (
    auth.uid() = teacher_id 
    AND status = 'pending'
  );

CREATE POLICY "Teachers can update own pending payout_requests" ON public.payout_requests
  FOR UPDATE USING (
    auth.uid() = teacher_id 
    AND status = 'pending'
  ) WITH CHECK (
    auth.uid() = teacher_id 
    AND status = 'pending' -- Strictly prevents them from modifying the status to approved!
  );


-- =========================================================================
-- 2. HARDENING QUIZ ATTEMPTS (Prevent Students from editing or deleting scores!)
-- =========================================================================
DROP POLICY IF EXISTS "Users can view their own attempts" ON public.quiz_attempts;
DROP POLICY IF EXISTS "Users can view their own quiz attempts" ON public.quiz_attempts;

-- Allow students to view their own quiz attempts
CREATE POLICY "Students can view own quiz_attempts" ON public.quiz_attempts
  FOR SELECT USING (auth.uid() = user_id);

-- Allow students to submit new quiz attempts
CREATE POLICY "Students can insert own quiz_attempts" ON public.quiz_attempts
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Explicitly BLOCK update/delete for regular users (Only admins have ALL access via is_admin policies)
-- (We do this by not creating any UPDATE/DELETE policies for non-admin users, keeping them restricted)


-- =========================================================================
-- 3. HARDENING EARNING REPORTS (Allow Teachers to securely view only their own earnings)
-- =========================================================================
DROP POLICY IF EXISTS "Teachers can view own earning_reports" ON public.earning_reports;
CREATE POLICY "Teachers can view own earning_reports" ON public.earning_reports
  FOR SELECT USING (auth.uid() = teacher_id);
