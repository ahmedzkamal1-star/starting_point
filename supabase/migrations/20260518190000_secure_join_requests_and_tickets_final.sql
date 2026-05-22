-- Secure All Remaining Administrative, Log, Configuration, and Upload Tables (Final Robust Enforcement)
-- Created on 2026-05-18T15:10:00Z

-- =========================================================================
-- 1. SECURING LOG TABLES (Only Admins have access)
-- =========================================================================

-- Admin Logs
ALTER TABLE public.admin_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins full access on admin_logs" ON public.admin_logs;
CREATE POLICY "Admins full access on admin_logs" ON public.admin_logs
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Security Logs
ALTER TABLE public.security_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins full access on security_logs" ON public.security_logs;
CREATE POLICY "Admins full access on security_logs" ON public.security_logs
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Banned Words Logs
ALTER TABLE public.banned_words_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins full access on banned_words_log" ON public.banned_words_log;
CREATE POLICY "Admins full access on banned_words_log" ON public.banned_words_log
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- Student Activity Logs
ALTER TABLE public.student_activity_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins full access on student_activity_logs" ON public.student_activity_logs;
CREATE POLICY "Admins full access on student_activity_logs" ON public.student_activity_logs
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- =========================================================================
-- 2. SECURING CONFIGURATION & SETTINGS TABLES
-- =========================================================================

-- App Configs (Read-only for all, managed by Admin)
ALTER TABLE public.app_configs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view app_configs" ON public.app_configs;
CREATE POLICY "Anyone can view app_configs" ON public.app_configs
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can manage app_configs" ON public.app_configs;
CREATE POLICY "Admins can manage app_configs" ON public.app_configs
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- System Settings (Read-only for all, managed by Admin)
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view system_settings" ON public.system_settings;
CREATE POLICY "Anyone can view system_settings" ON public.system_settings
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can manage system_settings" ON public.system_settings;
CREATE POLICY "Admins can manage system_settings" ON public.system_settings
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- =========================================================================
-- 3. SECURING JOIN REQUESTS & COMMUNITY FEATURES
-- =========================================================================

-- Join Requests (Submit-only for applicants, managed by Admin)
ALTER TABLE public.join_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admins full access on join_requests" ON public.join_requests;
CREATE POLICY "Admins full access on join_requests" ON public.join_requests
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

DROP POLICY IF EXISTS "Authenticated users can submit join requests" ON public.join_requests;
CREATE POLICY "Authenticated users can submit join requests" ON public.join_requests
  FOR INSERT WITH CHECK (
    auth.role() = 'authenticated'
  );

DROP POLICY IF EXISTS "Users can view own join requests" ON public.join_requests;
CREATE POLICY "Users can view own join requests" ON public.join_requests
  FOR SELECT USING (
    auth.uid() = user_id
  );

-- Community Events (View-only for members, managed by Admin/Teacher)
ALTER TABLE public.community_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members can view community_events" ON public.community_events;
CREATE POLICY "Members can view community_events" ON public.community_events
  FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Admins/Teachers can manage community_events" ON public.community_events;
CREATE POLICY "Admins/Teachers can manage community_events" ON public.community_events
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher'))
  );

-- Community Polls (View-only for members, managed by Admin/Teacher)
ALTER TABLE public.community_polls ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members can view community_polls" ON public.community_polls;
CREATE POLICY "Members can view community_polls" ON public.community_polls
  FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Admins/Teachers can manage community_polls" ON public.community_polls;
CREATE POLICY "Admins/Teachers can manage community_polls" ON public.community_polls
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher'))
  );

-- Poll Votes (Submit-only for members, read-only, managed by Admin/Teacher)
ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members can view poll_votes" ON public.poll_votes;
CREATE POLICY "Members can view poll_votes" ON public.poll_votes
  FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Members can insert own poll_votes" ON public.poll_votes;
CREATE POLICY "Members can insert own poll_votes" ON public.poll_votes
  FOR INSERT WITH CHECK (
    auth.uid() = user_id
  );


-- =========================================================================
-- 4. SECURING UPLOADS, DAILY REWARDS LOGS & PROGRESS
-- =========================================================================

-- Uploads (View-only for members, insert by owner, managed by Admin/Teacher)
ALTER TABLE public.uploads ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members can view uploads" ON public.uploads;
CREATE POLICY "Members can view uploads" ON public.uploads
  FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Users can insert own uploads" ON public.uploads;
CREATE POLICY "Users can insert own uploads" ON public.uploads
  FOR INSERT WITH CHECK (
    auth.role() = 'authenticated'
  );

DROP POLICY IF EXISTS "Admins/Teachers can manage uploads" ON public.uploads;
CREATE POLICY "Admins/Teachers can manage uploads" ON public.uploads
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher'))
  );

-- Daily Rewards Log (View own logs only)
ALTER TABLE public.daily_rewards_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own daily_rewards_log" ON public.daily_rewards_log;
CREATE POLICY "Users can view own daily_rewards_log" ON public.daily_rewards_log
  FOR SELECT USING (
    auth.uid() = student_id
  );
