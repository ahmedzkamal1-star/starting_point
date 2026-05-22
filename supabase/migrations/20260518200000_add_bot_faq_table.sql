-- Create bot_faq table to support offline / rule-based prepared answers
CREATE TABLE IF NOT EXISTS public.bot_faq (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trigger_keyword VARCHAR(255) NOT NULL UNIQUE,
    response_text TEXT NOT NULL,
    action_type VARCHAR(50), -- 'wallet', 'support', 'courses'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable Row Level Security (RLS)
ALTER TABLE public.bot_faq ENABLE ROW LEVEL SECURITY;

-- RLS Policies
DROP POLICY IF EXISTS "Allow authenticated users to view FAQs" ON public.bot_faq;
CREATE POLICY "Allow authenticated users to view FAQs" ON public.bot_faq
    FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Admins full access on bot_faq" ON public.bot_faq;
CREATE POLICY "Admins full access on bot_faq" ON public.bot_faq
    FOR ALL USING (
        EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
    );

-- Seed some default prepared FAQ answers
INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('شحن', 'يمكنك شحن محفظتك الرقمية بسهولة باستخدام كروت الشحن، فوري، أو المحافظ الإلكترونية لشراء الكورسات فوراً. اضغط على زر المحفظة أدناه لبدء الشحن.', 'wallet')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('دعم', 'فريق الدعم الفني متواجد لمساعدتك دائماً لحل أي مشكلة تقنية تواجهك في المنصة. يمكنك التواصل معنا مباشرة.', 'support')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;

INSERT INTO public.bot_faq (trigger_keyword, response_text, action_type)
VALUES 
('كورس', 'منصة One Pixel تقدم لك نخبة من أفضل المعلمين وأقوى المناهج والكورسات التعليمية التفاعلية. اضغط للبحث عن كورسك المفضل.', 'courses')
ON CONFLICT (trigger_keyword) DO UPDATE 
SET response_text = EXCLUDED.response_text, action_type = EXCLUDED.action_type;
