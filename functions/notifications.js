const admin = require('firebase-admin');

/**
 * إشعار عند تلقي رسالة جديدة في المجتمع
 */
exports.notifyNewMessage = async (snap, context) => {
    const message = snap.data();
    const communityId = message.communityId;
    const senderName = message.senderName || 'عضو';

    try {
        // جلب معلومات المجموعة والأعضاء
        const groupDoc = await admin.firestore().collection('chat_groups').doc(communityId).get();
        if (!groupDoc.exists) return;

        const members = groupDoc.data().members || [];
        const groupName = groupDoc.data().name || 'المجتمع';

        // إرسال إشعار لكل عضو باستثناء المرسل
        const tokens = [];
        for (const uid of members) {
            if (uid === message.senderId) continue;
            
            const userDoc = await admin.firestore().collection('users').doc(uid).get();
            const fcmToken = userDoc.data()?.fcmToken;
            if (fcmToken) tokens.push(fcmToken);
        }

        if (tokens.length === 0) return;

        const payload = {
            notification: {
                title: `رسالة جديدة في ${groupName}`,
                body: `${senderName}: ${message.text || '📷 أرسل صورة'}`,
            },
            data: {
                type: 'community_chat',
                communityId: communityId,
                click_action: 'FLUTTER_NOTIFICATION_CLICK',
            }
        };

        return admin.messaging().sendToDevice(tokens, payload);
    } catch (error) {
        console.error('Notification Error:', error);
    }
};

/**
 * إشعار بطلب سحب أرباح جديد
 */
exports.notifyNewPayout = async (snap, context) => {
    const payout = snap.data();
    
    // جلب تكنات المدير
    const admins = await admin.firestore().collection('users').where('role', '==', 'admin').get();
    const tokens = [];
    admins.forEach(doc => {
        const token = doc.data().fcmToken;
        if (token) tokens.push(token);
    });

    if (tokens.length === 0) return;

    const payload = {
        notification: {
            title: 'طلب سحب رصيد جديد 💰',
            body: `المعلم ${payout.teacherName} طلب سحب ${payout.amount} ج.م`,
        },
        data: {
            type: 'admin_payout',
        }
    };

    return admin.messaging().sendToDevice(tokens, payload);
};
