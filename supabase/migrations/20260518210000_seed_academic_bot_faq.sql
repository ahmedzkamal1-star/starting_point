-- Seed rich academic intents into the bot_faq table to ensure 100% high fidelity local fallback
-- Created on 2026-05-18T16:35:00Z

-- 1. Seed 'درجات' for exams_dashboard
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('درجات', 'يا صديقي، لقد قمت بتحليل أدائك في الامتحانات بدقة. إليك تقريرك الأكاديمي الشامل الذي يوضح معدل درجاتك ونقاطك الحالية 📊:', 'exams_dashboard')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

-- 2. Seed 'ضعف' for weak_subjects
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('ضعف', 'قمت بتحليل نقاط الضعف والقوة بناءً على درجاتك في المواد المختلفة لمساعدتك في التركيز على ما تحتاجه 📈:', 'weak_subjects')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

-- 3. Seed 'توصيات' for recommendations
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('توصيات', 'بصفتي مرشدك الأكاديمي، إليك توصيات ونصائح مخصصة لرفع مستواك الدراسي فوراً والتركيز على نقاط التحسين 🚀:', 'recommendations')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

-- 4. Seed 'بياناتي' for profile
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('بياناتي', 'أهلاً بك! إليك بياناتك الحالية المسجلة في منصتنا بشكل آمن ومحمي بالكامل 🔒:', 'profile')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

-- 5. Seed 'مدرسين' for teachers
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('مدرسين', 'يا صديقي، إليك قائمة بأبرز معلمي منصة One Pixel المتاحين لمساعدتك في رحلتك التعليمية 👨‍🏫✨:', 'teachers')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;
