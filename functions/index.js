const functions = require('firebase-functions');
const admin = require('firebase-admin');

// تهيئة Firebase Admin مرة واحدة فقط
if (admin.apps.length === 0) {
    admin.initializeApp();
}

const notifications = require('./notifications');
const paymob = require('./paymob');
const mux = require('./mux');

/**
 * دالة تهيئة المستخدم الجديد (Auth Trigger)
 */
exports.onUserCreated = functions.auth.user().onCreate(async (user) => {
    const { uid, email, displayName, photoURL } = user;
    
    try {
        // 1. إنشاء وثيقة المستخدم في Firestore
        const userRef = admin.firestore().collection('users').doc(uid);
        await userRef.set({
            email: email || '',
            name: displayName || 'طالب متميز',
            photoUrl: photoURL || null,
            role: 'student',
            isFrozen: false,
            isApproved: false,
            points: 10, // نقاط ترحيب بـ 10 نقاط
            balance: 0.0,
            wishlist: [],
            enrolledCourses: [],
            completedItems: [],
            fcmToken: '',
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            lastLogin: admin.firestore.FieldValue.serverTimestamp(),
        });

        // 2. إرسال إشعار ترحيبي للنظام (اختياري)
        console.log(`✨ New user created: ${displayName || email} (${uid})`);
        
        return null;
    } catch (error) {
        console.error('Error in onUserCreated:', error);
        return null;
    }
});

/**
 * دوال Paymob (HTTP Webhooks)
 */
exports.paymobWebhook = functions.https.onRequest((req, res) => {
    return paymob.handlePaymobWebhook(req, res);
});

/**
 * دوال الإشعارات (Firestore Triggers)
 */
exports.onNewMessage = functions.firestore
    .document('community_messages/{messageId}')
    .onCreate((snap, context) => {
        return notifications.notifyNewMessage(snap, context);
    });

exports.onNewPayout = functions.firestore
    .document('payout_requests/{payoutId}')
    .onCreate((snap, context) => {
        return notifications.notifyNewPayout(snap, context);
    });

/**
 * دوال Mux (Callable)
 */
exports.getMuxToken = functions.https.onCall(async (data, context) => {
    return mux.getMuxToken(data, context);
});

/**
 * دالة اختبار الإشعارات (للأغراض البرمجية)
 */
exports.sendTestNotification = functions.https.onCall(async (data, context) => {
    const { token, title, body } = data;
    if (!token) throw new functions.https.HttpsError('invalid-argument', 'Token is required');

    const message = {
        token,
        notification: {
            title: title || 'اختبار الإشعارات 🔔',
            body: body || 'هذا إشعار تجريبي من خوادم "One Pixel"',
        },
        data: {
            type: 'test',
        }
    };
    
    try {
        const response = await admin.messaging().send(message);
        return { success: true, messageId: response };
    } catch (error) {
        console.error('Test Notification Error:', error);
        return { success: false, error: error.message };
    }
});
