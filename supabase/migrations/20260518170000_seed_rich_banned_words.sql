-- Seeding a comprehensive list of Banned Words and Moderation Keywords
-- Created on 2026-05-18T14:45:00Z

-- Empty existing fallback words to prevent duplicates
DELETE FROM public.banned_words WHERE added_by IS NULL OR added_by = '00000000-0000-0000-0000-000000000000'::uuid;

-- Insert a premium, robust moderation dictionary (categorized by severity and type)
INSERT INTO public.banned_words (word, severity, category, is_active, added_by) VALUES
-- 1. High Profanity (الشتائم والألفاظ الحادة جداً)
('سكس', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('نيك', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('قحبة', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('شرموطة', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('شرموط', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('كسم', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('زبي', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('متناك', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('عرص', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('خول', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('منيوك', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('طيز', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('ديوث', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('قواد', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('احبة', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('شرمطه', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('كسك', 'high', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),
('شاذ', 'medium', 'profanity', true, '00000000-0000-0000-0000-000000000000'::uuid),

-- 2. General Slang / Insults (الشتائم والعبارات الهجومية العامة)
('كلب', 'medium', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('حمار', 'medium', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('غبي', 'low', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('خرا', 'medium', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('زق', 'medium', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('لعنة', 'low', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('ابن الكلب', 'medium', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('ابن الشرموطة', 'high', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('يا عرص', 'high', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('يا معرص', 'high', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),
('يا خول', 'high', 'harassment', true, '00000000-0000-0000-0000-000000000000'::uuid),

-- 3. Spam & External Groups (محاربة السبام، سحب الطلاب، والجروبات الخارجية)
('جروب واتساب', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('جروب واتس', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('قناة تليجرام', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('قناة تيليجرام', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('جروب تليجرام', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('انضموا لجروب', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('رقم هاتف', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('كلمنا واتس', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('تواصل واتس', 'medium', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('فودافون كاش', 'low', 'spam', true, '00000000-0000-0000-0000-000000000000'::uuid),

-- 4. Scam & Cheating / Exploiting (الاحتيال، التخريب الأكاديمي، والتهكير)
('تسريب امتحان', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('تسريب الاختبار', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('تهكير التطبيق', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('هكر رصيد', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('ثغرة شحن', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('كود مجاني', 'medium', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid),
('تعديل درجات', 'high', 'scam', true, '00000000-0000-0000-0000-000000000000'::uuid)
ON CONFLICT (word) DO UPDATE 
SET severity = EXCLUDED.severity, 
    category = EXCLUDED.category, 
    is_active = EXCLUDED.is_active;
