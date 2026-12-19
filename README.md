# لمّة (Lamma)

## الخطوات
1. اعمل حساب مجاني على supabase.com > New project (اختار أقرب Region).
2. من SQL Editor الصق محتوى `supabase/schema.sql` كله واضغط Run.
3. من Authentication > Sign In / Providers > Email: اقفل خيار **Confirm email**.
4. من Project Settings > API انسخ `Project URL` و `anon public key` وحطهم في `lib/config.dart`.
5. ارفع المشروع على GitHub، وفي Codemagic اختار الريبو (هيقرأ `codemagic.yaml`) واعمل Build.
6. نزّل الـ APK وثبته. اعمل حسابين على موبايلين (أو موبايل وصاحبك) وجرب.
