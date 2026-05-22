---
description: إعداد Firebase وتأكيد الاتصال على Android & iOS
---

## خطوات إعداد Firebase للمشروع

1. **فتح Firebase Console**
   - انتقل إلى https://console.firebase.google.com/.
   - اختر المشروع الحالي أو أنشئ مشروعًا جديدًا إذا لم يكن موجودًا.

2. **إضافة تطبيق Android**
   - في لوحة المشروع، اضغط على أيقونة Android.
   - أدخل حزمة التطبيق: `com.startingpoint.startingPoint` (تأكد من أنها نفس الحزمة في `android/app/src/main/kotlin/com/startingpoint/starting_point/MainActivity.kt`).
   - احفظ ثم **حمّل** ملف `google-services.json`.
   - ضع الملف في المسار:
     ```
     starting_point/android/app/src/main/google-services.json
     ```
   - تأكد من أن `android/app/build.gradle` يحتوي على:
     ```gradle
     apply plugin: 'com.google.gms.google-services'
     ```
     وأن `buildscript` يضم الاعتماد:
     ```gradle
     classpath 'com.google.gms:google-services:4.3.15'
     ```

3. **إضافة تطبيق iOS**
   - في لوحة المشروع، اضغط على أيقونة iOS.
   - أدخل معرف الحزمة: `com.startingpoint.startingPoint`.
   - حمّل ملف `GoogleService-Info.plist`.
   - ضع الملف في المسار:
     ```
     starting_point/ios/Runner/GoogleService-Info.plist
     ```
   - افتح `ios/Runner.xcworkspace` وتأكد من أن الملف مضاف إلى مجموعة المشروع في Xcode.

4. **تحديث ملفات الخيارات**
   - إذا قمت بتغيير أي مفاتيح أو معرفات، شغّل أمر FlutterFire لتجديد `firebase_options.dart`:
     ```bash
     flutterfire configure
     ```
   - سيُحدّث هذا الملف تلقائيًا داخل `lib/firebase_options.dart`.

5. **تأكيد إعداد `.firebaserc`**
   - افتح `.firebaserc` وتأكد من أن المفتاح `projects` يشير إلى معرف المشروع الصحيح (`starting-point-bfd03`).
   - إذا كان غير صحيح، عدّل الملف ليصبح:
     ```json
     {
       "projects": {
         "default": "starting-point-bfd03"
       }
     }
     ```

6. **اختبار التهيئة في التطبيق**
   - أضف سطر تصحيح مؤقت في `lib/main.dart` بعد `Firebase.initializeApp(...)`:
     ```dart
     debugPrint('✅ Firebase initialized: ${DefaultFirebaseOptions.currentPlatform.projectId}');
     ```
   - شغّل التطبيق على محاكي Android أو iOS:
     ```bash
     flutter run
     ```
   - تحقق من عدم ظهور أي استثناء في الـ console.

7. **اختبار الوصول إلى Firestore** (اختياري)
   - أضف الكود التالي في أي شاشة لتأكيد الاتصال بـ Firestore:
     ```dart
     FirebaseFirestore.instance.collection('test').get().then((snap) {
       debugPrint('Firestore reachable, ${snap.docs.length} docs');
     }).catchError((e) => debugPrint('❌ Firestore error: $e'));
     ```
   - راقب الـ console للتأكد من أن الاتصال ناجح.

8. **إضافة ملفات الإعداد إلى .gitignore**
   - افتح `.gitignore` وأضف السطرين التاليين لضمان عدم رفع ملفات الإعداد الحساسة إلى المستودع العام:
     ```
     /android/app/google-services.json
     /ios/Runner/GoogleService-Info.plist
     ```

9. **تأكيد تشغيل التطبيق بدون أخطاء**
   - بعد تنفيذ جميع الخطوات، أعد تشغيل التطبيق مرة أخرى وتأكد من أن الشاشة الرئيسية تظهر بدون رسائل خطأ متعلقة بـ Firebase.

---
**ملاحظة**: إذا واجهت أي مشكلة أثناء أي خطوة، أعدّ قراءة رسائل الخطأ في الـ console، وتأكد من أن مسارات الملفات ومفاتيح الحزمة مطابقة تمامًا لتلك الموجودة في Firebase Console.
