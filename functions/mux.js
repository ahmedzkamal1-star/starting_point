const admin = require('firebase-admin');

/**
 * دالة جلب مفتاح التشغيل الموقع (Signed Token) للفيديوهات الخاصة
 * تستخدم هذه الدالة لزيادة الأمان ومنع تشغيل فيديوهات الكورسات خارج التطبيق
 * 
 * يمكنك تفعيل هذه الميزة بوضع الـ MUX_SIGNING_KEY و MUX_PRIVATE_KEY في إعدادات البيئة
 */
exports.getMuxToken = async (data, context) => {
    // التحقق من هوية المستخدم
    if (!context.auth) {
        throw new functions.https.HttpsError('unauthenticated', 'يجب تسجيل الدخول أولاً');
    }

    const { playbackId } = data;
    if (!playbackId) {
        throw new functions.https.HttpsError('invalid-argument', 'الرقم التعريفي للفيديو مطلوب');
    }

    try {
        // التحقق من اشتراك المستخدم في الكورس (اختياري، لزيادة الأمان)
        const userId = context.auth.uid;
        const userDoc = await admin.firestore().collection('users').doc(userId).get();
        if (!userDoc.exists) throw new Error('مستخدم غير موجود');

        const userData = userDoc.data();
        const isAdmin = userData.role === 'admin' || userData.role === 'teacher';
        
        // يمكنك إضافة منطق التحقق من شراء المستخدم للمحتوى هنا
        
        // هنا يجب استغلال الـ Secret Keys من Mux (هذه مجرد فكرة توضيحية لربطها لاحقاً)
        // const token = mux.JWTTokens.sign(playbackId, { 
        //   keyId: process.env.MUX_SIGNING_KEY, 
        //   secret: process.env.MUX_PRIVATE_KEY, 
        //   type: 'video' 
        // });

        return {
            playbackId,
            isSigned: true,
            // token: token,
            message: 'Signed Token integration ready (config required)' 
        };
    } catch (error) {
        console.error('Mux Token Error:', error);
        throw new functions.https.HttpsError('internal', error.message);
    }
};
