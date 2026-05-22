-- Migration to safely enable Realtime replication for core database tables
-- Created on 2026-05-17T23:00:00Z

DO $$
DECLARE
  v_table TEXT;
  v_tables TEXT[] := ARRAY[
    'transactions',
    'recharge_requests',
    'payout_requests',
    'profiles',
    'courses',
    'points_log',
    'violations',
    'complaints',
    'coupons',
    'charge_codes'
  ];
BEGIN
  -- Recreate publication if needed or dynamically add tables to supabase_realtime
  FOREACH v_table IN ARRAY v_tables LOOP
    BEGIN
      -- Check if table exists in public schema before adding to publication
      IF EXISTS (SELECT 1 FROM pg_tables WHERE tablename = v_table AND schemaname = 'public') THEN
        -- Add to publication if not already a member
        IF NOT EXISTS (
          SELECT 1 
          FROM pg_publication_rel pr 
          JOIN pg_publication p ON p.oid = pr.prpubid 
          JOIN pg_class c ON c.oid = pr.prrelid 
          WHERE p.pubname = 'supabase_realtime' AND c.relname = v_table
        ) THEN
          EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE %I', v_table);
          RAISE NOTICE 'Successfully enabled Realtime replication for table: %', v_table;
        ELSE
          RAISE NOTICE 'Table % is already in supabase_realtime publication.', v_table;
        END IF;
      ELSE
        RAISE NOTICE 'Table % does not exist in the public schema.', v_table;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- Log notice and continue with remaining tables to prevent total block
      RAISE WARNING 'Failed to enable Realtime for table %: %', v_table, SQLERRM;
    END;
  END LOOP;
END;
$$;
