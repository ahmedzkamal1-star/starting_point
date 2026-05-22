const admin = require('firebase-admin');
const https = require('https');

// إعدادات Supabase (يجب التأكد من صحتها من ملف main.dart)
const SUPABASE_URL = 'gopolwcxcbmrxyyamuqv.supabase.co';
const SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdvcG9sd2N4Y2Jtcnh5eWFtdXF2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzYyODI2NTUsImV4cCI6MjA5MTg1ODY1NX0.ufOqqo1DJsHgJODmjxH7p8ceoSZg02oyI5OrC0G1Pi0';

exports.handlePaymobWebhook = async (req, res) => {
    try {
        const data = req.body.obj;
        const isSuccess = data.success === true;
        const isPending = data.pending === false; // التأكد أنها ليست معلقة
        
        if (isSuccess && isPending) {
            const amount = data.amount_cents / 100;
            const userId = data.order.shipping_data.extra_description;
            const transactionId = data.id;

            console.log(`💰 Processing Payment: ${amount} EGP for User: ${userId}`);

            // 1. تحديث Supabase (عن طريق REST API مباشرة لعدم وجود مكتبة مثبتة)
            const supabaseUpdateData = JSON.stringify({
                p_user_id: userId,
                p_amount: amount,
                p_status: 'completed',
                p_description: `شحن آلي (Paymob) - رقم: ${transactionId}`
            });

            // ملاحظة: يُفضل استخدام RPC في Supabase لضمان الأمان والـ Atomicity
            const options = {
                hostname: SUPABASE_URL,
                path: '/rest/v1/rpc/handle_automatic_topup',
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                    'apikey': SUPABASE_KEY,
                    'Authorization': `Bearer ${SUPABASE_KEY}`
                }
            };

            const supabaseReq = https.request(options, (supabaseRes) => {
                console.log(`Supabase Response Status: ${supabaseRes.statusCode}`);
            });

            supabaseReq.on('error', (error) => {
                console.error('Supabase Update Error:', error);
            });

            supabaseReq.write(supabaseUpdateData);
            supabaseReq.end();

            // 2. تحديث النسخة الاحتياطية في Firebase (اختياري)
            try {
                const userRef = admin.firestore().collection('users').doc(userId);
                await userRef.update({
                    balance: admin.firestore.FieldValue.increment(amount)
                });
            } catch (e) {
                console.log('Firebase sync skipped or failed');
            }

            return res.status(200).send('Success');
        }

        return res.status(200).send('No Action Needed');
    } catch (error) {
        console.error('❌ Paymob Webhook Critical Error:', error);
        return res.status(500).send('Internal Error');
    }
};
