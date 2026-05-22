# ⚡ دليل سريع المرجع - PremiumLoading

## 🚀 ابدأ في دقيقة

### 1. الاستخدام عبر الـ Context (الأسهل):
```dart
// للإظهار
context.showPremiumLoading(message: 'جاري التحميل...', style: LoadingStyle.pulse);

// للإخفاء
context.hidePremiumLoading();
```

### 2. الاستخدام كـ Widget:
```dart
return PremiumLoading(
  message: 'يرجى الانتظار',
  style: LoadingStyle.dots,
  primaryColor: Colors.blue,
);
```

### 3. الاستخدام كـ Overlay (بدون Dialog):
```dart
PremiumLoadingOverlay.show(context: context, message: 'تحميل...');
// ...
PremiumLoadingOverlay.hide();
```

## 🎨 الأنماط المتاحة:
- `LoadingStyle.dots`: نقاط متلاشية.
- `LoadingStyle.bubbles`: فقاعات دوارة.
- `LoadingStyle.pulse`: نبضات (للعروض التقنية).
- `LoadingStyle.spinner`: دوران عصري.
- `LoadingStyle.skeleton`: تأثير الهيكل العظمي.
- `LoadingStyle.network`: الرسوم المتحركة Lottie.
