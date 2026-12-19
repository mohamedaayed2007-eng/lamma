# لمّة (Lamma) — النسخة 2

تطبيق شات بـ Flutter + Supabase فيه:

- رسايل نصية، صور من المعرض أو الكاميرا، فيديو، ملفات، موقع، ورسايل صوتية.
- تعديل الاسم والصورة الشخصية.
- حالة اتصال (متصل / آخر ظهور) وعلامات القراءة، وفرق بين «وصلت» (✓✓ رمادي) و«اتقرأت» (✓✓ أزرق).
- جروبات: إنشاء مجموعة وإضافة أعضاء وشات جواها.
- مكالمات صوتية (WebRTC).
- ثيمات ألوان + خلفيات للمحادثات + وضع فاتح/داكن.
- إشعارات لما التطبيق مقفول (FCM).

## 1) تحديث قاعدة البيانات (مهم)

افتح Supabase > SQL Editor وشغّل ملف `supabase/schema.sql` كله مرة واحدة.
الملف آمن لو اتشغل تاني: بيضيف الأعمدة والجداول والباكيدج والسياسات الجديدة.

## 2) الإشعارات (Firebase) — اختياري

لو مش هتعمل الإشعارات، التطبيق هيفضل شغال عادي. عشان الإشعارات تشتغل والتطبيق مقفول:

1. اعمل مشروع على Firebase Console وضيف تطبيق Android باسم الحزمة:
   `com.lamma.lamma`
2. نزّل ملف `google-services.json` من Firebase وافتكر القيم دي:
   - `FIREBASE_API_KEY` = `current_key` جوه `api_key`
   - `FIREBASE_APP_ID` = `mobilesdk_app_id`
   - `FIREBASE_MESSAGING_SENDER_ID` = `project_number`
   - `FIREBASE_PROJECT_ID` = `project_id`
   حطهم في Codemagic > Environment variables.
3. من Firebase > Project settings > Service accounts > Generate new private key.
   احفظ الملف (اسمه عادة service-account.json).
4. نزّل Supabase CLI على الكمبيوتر واعمل:
   ```
   supabase login
   supabase link --project-ref neglhhahqkrmlulfehpm
   supabase secrets set FIREBASE_SERVICE_ACCOUNT="$(cat service-account.json)"
   supabase functions deploy push-on-message
   ```
   بعد كده التطبيق يبعت طلب للدالة `push-on-message` كل مرة حد يبعت رسالة، والدالة تبعت إشعار للمستلم.

## 3) بناء الـ APK

ارفع المشروع على GitHub وابني من Codemagic (هيقرأ `codemagic.yaml`).
الملف بيضيف صلاحيات الإنترنت والمايك والكاميرا والموقع والإشعارات، وبيظبط minSdk = 24 للمكالمات.

## ملاحظات وحدود النسخة الحالية

- **المكالمات الصوتية** تحتاج الطرفين يكونوا فاتحين التطبيق (مفيش رنين لما التطبيق مقفول).
  المكالمة بتستخدم سيرفرات STUN مجانية، فنادرًا ممكن متوصلش على شبكات مقفولة جدًا.
- **الإشعارات** تحتاج خطوات Firebase فوق. من غيرها الرسايل توصل لما تفتح التطبيق بس.
- **الجروبات**: إنشاء وإضافة أعضاء وشات جواها. مفيش حاليًا إدارة أعضاء/إزالة أعضاء.
