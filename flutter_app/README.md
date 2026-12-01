# مشغّل الموسيقى (Flutter)

ارفع كل الملفات إلى جذر مستودع GitHub.

مهم: ملف البناء يجب أن يكون في المسار التالي بالضبط:

    .github/workflows/build.yml

إذا لم يظهر المجلد `.github` بعد الرفع (بعض مدراء الملفات والرفع من الجوال يتجاهلون المجلدات المخفية):
1. افتح المستودع في GitHub ← Add file ← Create new file
2. اكتب في خانة الاسم: `.github/workflows/build.yml`
3. الصق محتوى الملف `build.yml` الموجود في جذر هذا المشروع ← Commit changes
4. افتح تبويب Actions ← Build APK ← Run workflow
