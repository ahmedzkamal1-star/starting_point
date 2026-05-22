-- Migration to align transactions table columns
-- Created on 2026-05-18T13:36:00Z

ALTER TABLE transactions ADD COLUMN IF NOT EXISTS student_name TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS teacher_id UUID;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS teacher_name TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS platform_fee NUMERIC DEFAULT 0.0;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS teacher_net NUMERIC DEFAULT 0.0;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS item_name TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS course_name TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'completed';
