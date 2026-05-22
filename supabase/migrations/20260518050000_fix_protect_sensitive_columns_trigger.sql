-- Fix protect_sensitive_columns trigger function to allow system-level updates from secure RPCs
-- Created on 2026-05-18T14:00:00Z

CREATE OR REPLACE FUNCTION protect_sensitive_columns()
RETURNS TRIGGER
AS $$
BEGIN
    -- 1. Allow the update immediately if the executing PostgreSQL role is a superuser or system role (e.g. postgres, supabase_admin)
    -- This is critical for SECURITY DEFINER RPC functions to perform atomic updates
    IF current_user IN ('postgres', 'supabase_admin') THEN
        RETURN NEW;
    END IF;

    -- 2. Otherwise, restrict client-side updates (via direct Supabase client libraries) to admins only
    IF COALESCE((SELECT role FROM public.profiles WHERE id = auth.uid()), 'student') <> 'admin' THEN
        NEW.balance := OLD.balance;
        NEW.enrolled_courses := OLD.enrolled_courses;
        NEW.points := OLD.points;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
