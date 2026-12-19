// بيانات مشروع Supabase (مفتاح anon آمن إنه يتحط في التطبيق)
const supabaseUrl = 'https://neglhhahqkrmlulfehpm.supabase.co';
const supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5lZ2xoaGFocWtybWx1bGZlaHBtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc2OTI3NzYsImV4cCI6MjExMzI2ODc3Nn0.TfILxGA_EQX1IqYc7_Vt6j43qzmpPtx-Ifo5IBbaVzk';

// بيانات Firebase للإشعارات (تتحدد وقت البناء بـ --dart-define)
// لو فاضية، التطبيق يشتغل عادي من غير إشعارات.
const fbApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const fbAppId = String.fromEnvironment('FIREBASE_APP_ID');
const fbMessagingSenderId =
    String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
const fbProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

bool get firebaseConfigured =>
    fbApiKey.isNotEmpty &&
    fbAppId.isNotEmpty &&
    fbMessagingSenderId.isNotEmpty &&
    fbProjectId.isNotEmpty;
