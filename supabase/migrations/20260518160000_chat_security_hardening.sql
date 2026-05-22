-- Hardening Chat Security (Direct Messages, Chats, and Community Messages)
-- Created on 2026-05-18T14:40:00Z

-- =========================================================================
-- 1. HARDENING DIRECT CHATS (Private chat rooms between 2 users)
-- =========================================================================
DROP POLICY IF EXISTS "direct_policy" ON public.direct_chats;
DROP POLICY IF EXISTS "Allow All" ON public.direct_chats;
DROP POLICY IF EXISTS "Allow users to view their own direct chats" ON public.direct_chats;

-- Only participants (user1 or user2) can view their direct chats
CREATE POLICY "Users can view own direct_chats" ON public.direct_chats
  FOR SELECT USING (
    auth.uid() = user1_id 
    OR auth.uid() = user2_id
  );

-- Only participants can insert direct chats (with themselves as user1 or user2)
CREATE POLICY "Users can insert own direct_chats" ON public.direct_chats
  FOR INSERT WITH CHECK (
    auth.uid() = user1_id 
    OR auth.uid() = user2_id
  );

-- Only participants can update/delete their direct chats (e.g. updating last_message)
CREATE POLICY "Users can update own direct_chats" ON public.direct_chats
  FOR UPDATE USING (
    auth.uid() = user1_id 
    OR auth.uid() = user2_id
  ) WITH CHECK (
    auth.uid() = user1_id 
    OR auth.uid() = user2_id
  );


-- =========================================================================
-- 2. HARDENING DIRECT MESSAGES (1-to-1 private messages)
-- =========================================================================
DROP POLICY IF EXISTS "direct_msg_policy" ON public.direct_messages;
DROP POLICY IF EXISTS "Allow All" ON public.direct_messages;

-- Only members of the chat room can read the messages
CREATE POLICY "Users can view own direct_messages" ON public.direct_messages
  FOR SELECT USING (
    auth.uid() = sender_id 
    OR EXISTS (
      SELECT 1 FROM public.direct_chats 
      WHERE id = chat_id 
        AND (user1_id = auth.uid() OR user2_id = auth.uid())
    )
  );

-- Only senders who are part of the chat can insert messages
CREATE POLICY "Users can insert own direct_messages" ON public.direct_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id
    AND EXISTS (
      SELECT 1 FROM public.direct_chats 
      WHERE id = chat_id 
        AND (user1_id = auth.uid() OR user2_id = auth.uid())
    )
  );

-- Senders can update their own messages
CREATE POLICY "Users can update own direct_messages" ON public.direct_messages
  FOR UPDATE USING (
    auth.uid() = sender_id
  ) WITH CHECK (
    auth.uid() = sender_id
  );

-- Senders can delete their own messages
CREATE POLICY "Users can delete own direct_messages" ON public.direct_messages
  FOR DELETE USING (
    auth.uid() = sender_id
  );


-- =========================================================================
-- 3. HARDENING COMMUNITY MESSAGES (Group chats / Communities)
-- =========================================================================
DROP POLICY IF EXISTS "msg_policy" ON public.community_messages;
DROP POLICY IF EXISTS "Allow All" ON public.community_messages;
DROP POLICY IF EXISTS "community_messages_policy" ON public.community_messages;

-- Authenticated users can view community messages
CREATE POLICY "Users can view community_messages" ON public.community_messages
  FOR SELECT USING (auth.role() = 'authenticated');

-- Senders can insert community messages on their own behalf
CREATE POLICY "Users can insert own community_messages" ON public.community_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id
  );

-- Senders can update their own community messages
CREATE POLICY "Users can update own community_messages" ON public.community_messages
  FOR UPDATE USING (
    auth.uid() = sender_id
  ) WITH CHECK (
    auth.uid() = sender_id
  );

-- Senders can delete their own community messages
CREATE POLICY "Users can delete own community_messages" ON public.community_messages
  FOR DELETE USING (
    auth.uid() = sender_id
  );


-- =========================================================================
-- 4. HARDENING CHAT MESSAGES (General / Global chat fallback if used)
-- =========================================================================
DROP POLICY IF EXISTS "msg_policy" ON public.chat_messages;
DROP POLICY IF EXISTS "Allow All" ON public.chat_messages;

CREATE POLICY "Users can view chat_messages" ON public.chat_messages
  FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "Users can insert own chat_messages" ON public.chat_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id
  );

CREATE POLICY "Users can update own chat_messages" ON public.chat_messages
  FOR UPDATE USING (
    auth.uid() = sender_id
  ) WITH CHECK (
    auth.uid() = sender_id
  );

CREATE POLICY "Users can delete own chat_messages" ON public.chat_messages
  FOR DELETE USING (
    auth.uid() = sender_id
  );
