import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import 'login_screen.dart';
import '../../core/utils/route_transitions.dart';

/// شاشة الترحيب والتعريف بالمنصة
/// 
/// تعرض مميزات المنصة للمستخدم الجديد مع:
/// * تصميم تفاعلي سلس
/// * مؤشرات تقدم متحركة
/// * تجربة مستخدم محسنة
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with TickerProviderStateMixin {
  late PageController _pageController;
  int _currentPage = 0;
  late AnimationController _animationController;

  final List<OnboardingPage> _pages = [
    OnboardingPage(
      title: 'مرحباً بك في ون بيكسل',
      description: 'خطوتك الأولى نحو التفوق الدراسي مع أفضل المعلمين وأحدث التقنيات.',
      icon: '🚀',
      color: Colors.blue,
    ),
    OnboardingPage(
      title: 'محتوى مؤمن بالكامل',
      description: 'نستخدم أحدث تقنيات التشفير والعلامات المائية لحماية مجهودك وضمان خصوصيتك.',
      icon: '🛡️',
      color: Colors.green,
    ),
    OnboardingPage(
      title: 'تعلم واربح مكافآت',
      description: 'كل اختبار تجتازه يمنحك نقاطاً يمكنك استبدالها بكوبونات مميزة وجوائز.',
      icon: '🎁',
      color: Colors.orange,
    ),
    OnboardingPage(
      title: 'مجتمع تعليمي تفاعلي',
      description: 'تواصل مع المعلمين والطلاب، شارك في المناقشات، واستفد من خبرات الجميع.',
      icon: '👥',
      color: Colors.purple,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    // ✅ توحيد المفتاح مع splash_screen.dart لمنع تكرار شاشة الترحيب
    await prefs.setBool('is_first_time', false);
    await prefs.setBool('hasFinishedOnboarding', true); // للتوافقية
    if (!mounted) return;
    
    Navigator.pushReplacement(
      context,
      AppTransitions.fadeScaleRoute(const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // خلفية متدرجة
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.backgroundDark.withValues(alpha: 0.95),
                  AppTheme.backgroundDark,
                ],
              ),
            ),
          ),
          
          // صفحة العرض
          PageView.builder(
            controller: _pageController,
            itemCount: _pages.length,
            onPageChanged: (idx) => setState(() => _currentPage = idx),
            itemBuilder: (context, idx) {
              return _buildPageContent(_pages[idx], idx);
            },
          ),
          
          // شريط التحكم السفلي
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: _buildBottomBar(),
          ),
        ],
      ),
    );
  }

  Widget _buildPageContent(OnboardingPage page, int index) {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // الأيقونة مع تأثيرات
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      page.color.withValues(alpha: 0.2),
                      page.color.withValues(alpha: 0.05),
                    ],
                  ),
                ),
              ),
              Text(
                page.icon,
                style: const TextStyle(fontSize: 80),
              ).animate(
                effects: [
                  const ScaleEffect(
                    duration: Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                  ),
                ],
              ),
            ],
          ),
          
          const SizedBox(height: 40),
          
          // العنوان
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
          
          const SizedBox(height: 20),
          
          // الوصف
          Text(
            page.description,
            textAlign: TextAlign.center,
              style: const TextStyle(
              fontSize: 16,
              color: Colors.grey,
              height: 1.5,
            ),
          ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
          
          const SizedBox(height: 40),
          
          // مؤشر التقدم الخاص بالصفحة
          if (index == _pages.length - 1)
            _buildGetStartedButton()
          else
            _buildPageIndicator(page.color),
        ],
      ),
    );
  }

  Widget _buildPageIndicator(Color color) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.2),
      ),
      child: IconButton(
        onPressed: () => _pageController.nextPage(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        ),
        icon: Icon(Icons.arrow_forward_rounded, color: color, size: 30),
      ),
    );
  }

  Widget _buildGetStartedButton() {
    return ElevatedButton(
      onPressed: _finishOnboarding,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        elevation: 8,
        shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
      ),
      child: const Text(
        'ابدأ الآن',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    ).animate().scale(delay: 200.ms);
  }

  Widget _buildBottomBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // زر تخطي
        if (_currentPage < _pages.length - 1)
          TextButton(
            onPressed: _finishOnboarding,
            child: const Text(
              "تخطي",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          )
        else
          const SizedBox(width: 60),
        
        // نقاط التقدم
        Row(
          children: List.generate(
            _pages.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentPage == index ? 28 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentPage == index ? AppTheme.primaryColor : Colors.grey,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
        
        // زر التالي/بدء
        if (_currentPage < _pages.length - 1)
          TextButton(
            onPressed: () => _pageController.nextPage(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
            ),
            child: const Text(
              "التالي",
              style: TextStyle(color: AppTheme.primaryColor, fontSize: 16),
            ),
          )
        else
          const SizedBox(width: 60),
      ],
    );
  }
}

/// نموذج صفحة الترحيب
class OnboardingPage {
  final String title;
  final String description;
  final String icon;
  final Color color;

  const OnboardingPage({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
}
