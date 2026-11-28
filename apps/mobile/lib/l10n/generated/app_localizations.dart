import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'تظبيطه'**
  String get appName;

  /// No description provided for @onboardingTitle1.
  ///
  /// In ar, this message translates to:
  /// **'وظائف قريبة منك'**
  String get onboardingTitle1;

  /// No description provided for @onboardingBody1.
  ///
  /// In ar, this message translates to:
  /// **'اكتشف فرص العمل في المطاعم والكافيهات حولك في طنطا، وتقدم بخطوات بسيطة.'**
  String get onboardingBody1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In ar, this message translates to:
  /// **'أصحاب الأعمال في مكان واحد'**
  String get onboardingTitle2;

  /// No description provided for @onboardingBody2.
  ///
  /// In ar, this message translates to:
  /// **'أصحاب المطاعم والكافيهات يجدون المرشحين المناسبين في مكان واحد.'**
  String get onboardingBody2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In ar, this message translates to:
  /// **'كل شيء في تطبيق واحد'**
  String get onboardingTitle3;

  /// No description provided for @onboardingBody3.
  ///
  /// In ar, this message translates to:
  /// **'سواء كنت باحثاً عن عمل أو صاحب مطعم أو كافيه، سجّل الدخول وسيظهر لك ما يخصك فقط.'**
  String get onboardingBody3;

  /// No description provided for @skip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get next;

  /// No description provided for @getStarted.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الآن'**
  String get getStarted;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In ar, this message translates to:
  /// **'لدي حساب بالفعل'**
  String get alreadyHaveAccount;

  /// No description provided for @welcomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بك'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In ar, this message translates to:
  /// **'اختر نوع الحساب للمتابعة.'**
  String get welcomeBody;

  /// No description provided for @chooseAccountType.
  ///
  /// In ar, this message translates to:
  /// **'اختر نوع الحساب'**
  String get chooseAccountType;

  /// No description provided for @freelancerCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن فرصتك القادمة'**
  String get freelancerCardTitle;

  /// No description provided for @freelancerCardBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتشف فرص العمل، وابنِ ملفك المهني، وتواصل مع المطاعم والكافيهات.'**
  String get freelancerCardBody;

  /// No description provided for @freelancerCta.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة كباحث عن عمل'**
  String get freelancerCta;

  /// No description provided for @restaurantCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'شريك من المطاعم'**
  String get restaurantCardTitle;

  /// No description provided for @restaurantCardBody.
  ///
  /// In ar, this message translates to:
  /// **'أدر مطعمك، وانشر الوظائف، واعثر على المرشحين، واكتشف الموردين.'**
  String get restaurantCardBody;

  /// No description provided for @restaurantCta.
  ///
  /// In ar, this message translates to:
  /// **'دخول المطاعم'**
  String get restaurantCta;

  /// No description provided for @cafeCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'شريك من الكافيهات'**
  String get cafeCardTitle;

  /// No description provided for @cafeCardBody.
  ///
  /// In ar, this message translates to:
  /// **'أدر كافيهك، وانشر الوظائف، واعثر على المرشحين، واكتشف الموردين.'**
  String get cafeCardBody;

  /// No description provided for @cafeCta.
  ///
  /// In ar, this message translates to:
  /// **'دخول الكافيهات'**
  String get cafeCta;

  /// No description provided for @supplierCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'شريك من الموردين'**
  String get supplierCardTitle;

  /// No description provided for @supplierCardBody.
  ///
  /// In ar, this message translates to:
  /// **'اعرض منتجاتك، وأدر كتالوجك، وتواصل مع المطاعم والكافيهات.'**
  String get supplierCardBody;

  /// No description provided for @supplierCta.
  ///
  /// In ar, this message translates to:
  /// **'دخول الموردين'**
  String get supplierCta;

  /// No description provided for @closedSignupNote.
  ///
  /// In ar, this message translates to:
  /// **'حسابات المطاعم والكافيهات تُنشأ بواسطة فريق المنصة. للانضمام تواصل مع الدعم.'**
  String get closedSignupNote;

  /// No description provided for @login.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get login;

  /// No description provided for @phone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الموبايل'**
  String get phone;

  /// No description provided for @phoneOrEmail.
  ///
  /// In ar, this message translates to:
  /// **'رقم الموبايل أو البريد الإلكتروني'**
  String get phoneOrEmail;

  /// No description provided for @phoneOrEmailHint.
  ///
  /// In ar, this message translates to:
  /// **'01xxxxxxxxx أو name@example.com'**
  String get phoneOrEmailHint;

  /// No description provided for @phoneHint.
  ///
  /// In ar, this message translates to:
  /// **'01xxxxxxxxx'**
  String get phoneHint;

  /// No description provided for @password.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get password;

  /// No description provided for @signIn.
  ///
  /// In ar, this message translates to:
  /// **'دخول'**
  String get signIn;

  /// No description provided for @forgotPassword.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة المرور؟'**
  String get forgotPassword;

  /// No description provided for @signUp.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get signUp;

  /// No description provided for @createAccount.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get createAccount;

  /// No description provided for @fullName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالكامل'**
  String get fullName;

  /// No description provided for @confirmPassword.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get confirmPassword;

  /// No description provided for @emailOptional.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني (اختياري)'**
  String get emailOptional;

  /// No description provided for @city.
  ///
  /// In ar, this message translates to:
  /// **'المدينة'**
  String get city;

  /// No description provided for @tanta.
  ///
  /// In ar, this message translates to:
  /// **'طنطا'**
  String get tanta;

  /// No description provided for @acceptTerms.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على الشروط وسياسة الخصوصية'**
  String get acceptTerms;

  /// No description provided for @freelancerSignup.
  ///
  /// In ar, this message translates to:
  /// **'حساب باحث عن عمل'**
  String get freelancerSignup;

  /// No description provided for @passwordRule.
  ///
  /// In ar, this message translates to:
  /// **'8 أحرف على الأقل وتحتوي على حرف ورقم.'**
  String get passwordRule;

  /// No description provided for @otpTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد رقم الموبايل'**
  String get otpTitle;

  /// No description provided for @otpBody.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الكود المكوّن من 6 أرقام الذي أرسلناه إلى رقمك.'**
  String get otpBody;

  /// No description provided for @verify.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get verify;

  /// No description provided for @resend.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال'**
  String get resend;

  /// No description provided for @code.
  ///
  /// In ar, this message translates to:
  /// **'الكود'**
  String get code;

  /// No description provided for @activateAccount.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الحساب'**
  String get activateAccount;

  /// No description provided for @activateBody.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كود التفعيل الذي استلمته من فريق المنصة، ثم اختر كلمة مرور.'**
  String get activateBody;

  /// No description provided for @activationCode.
  ///
  /// In ar, this message translates to:
  /// **'كود التفعيل'**
  String get activationCode;

  /// No description provided for @setPassword.
  ///
  /// In ar, this message translates to:
  /// **'تعيين كلمة المرور'**
  String get setPassword;

  /// No description provided for @activate.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get activate;

  /// No description provided for @navHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get navHome;

  /// No description provided for @navJobs.
  ///
  /// In ar, this message translates to:
  /// **'الوظائف'**
  String get navJobs;

  /// No description provided for @navApplications.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي'**
  String get navApplications;

  /// No description provided for @navSaved.
  ///
  /// In ar, this message translates to:
  /// **'المحفوظة'**
  String get navSaved;

  /// No description provided for @navProfile.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get navProfile;

  /// No description provided for @navDashboard.
  ///
  /// In ar, this message translates to:
  /// **'لوحة التحكم'**
  String get navDashboard;

  /// No description provided for @navApplicants.
  ///
  /// In ar, this message translates to:
  /// **'المتقدمون'**
  String get navApplicants;

  /// No description provided for @navSuppliers.
  ///
  /// In ar, this message translates to:
  /// **'الموردون'**
  String get navSuppliers;

  /// No description provided for @navProducts.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات'**
  String get navProducts;

  /// No description provided for @navAnalytics.
  ///
  /// In ar, this message translates to:
  /// **'التحليلات'**
  String get navAnalytics;

  /// No description provided for @navSubscription.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك'**
  String get navSubscription;

  /// No description provided for @logout.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get logout;

  /// No description provided for @language.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get language;

  /// No description provided for @arabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @english.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @privacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والتحليلات'**
  String get privacyTitle;

  /// No description provided for @analyticsConsentLabel.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الجلسة لتحسين التطبيق'**
  String get analyticsConsentLabel;

  /// No description provided for @analyticsConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'نسجّل جلسات الاستخدام مع تعمية كل المدخلات والنصوص. لا نسجّل كلمات المرور ولا بيانات السيرة الذاتية.'**
  String get analyticsConsentBody;

  /// No description provided for @comingSoon.
  ///
  /// In ar, this message translates to:
  /// **'هذا القسم قيد التنفيذ'**
  String get comingSoon;

  /// No description provided for @comingSoonBody.
  ///
  /// In ar, this message translates to:
  /// **'تم تجهيز الهيكل والصلاحيات، وسيُبنى هذا القسم في المرحلة التالية.'**
  String get comingSoonBody;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @errorGeneric.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ. حاول مرة أخرى.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بالخادم. تحقق من الإنترنت.'**
  String get errorNetwork;

  /// No description provided for @loading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل…'**
  String get loading;

  /// No description provided for @noJobs.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وظائف متاحة الآن'**
  String get noJobs;

  /// No description provided for @noJobsBody.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تغيير المدينة أو تحقق لاحقاً.'**
  String get noJobsBody;

  /// No description provided for @activeJobs.
  ///
  /// In ar, this message translates to:
  /// **'وظائف منشورة'**
  String get activeJobs;

  /// No description provided for @totalApplicants.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المتقدمين'**
  String get totalApplicants;

  /// No description provided for @planLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخطة الحالية'**
  String get planLabel;

  /// No description provided for @daysRemaining.
  ///
  /// In ar, this message translates to:
  /// **'الأيام المتبقية'**
  String get daysRemaining;

  /// No description provided for @productsTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المنتجات'**
  String get productsTotal;

  /// No description provided for @productsActive.
  ///
  /// In ar, this message translates to:
  /// **'منتجات منشورة'**
  String get productsActive;

  /// No description provided for @profileViews.
  ///
  /// In ar, this message translates to:
  /// **'مشاهدات الملف'**
  String get profileViews;

  /// No description provided for @sessionRole.
  ///
  /// In ar, this message translates to:
  /// **'نوع الحساب'**
  String get sessionRole;

  /// No description provided for @freelancer.
  ///
  /// In ar, this message translates to:
  /// **'باحث عن عمل'**
  String get freelancer;

  /// No description provided for @restaurant.
  ///
  /// In ar, this message translates to:
  /// **'مطعم / كافيه'**
  String get restaurant;

  /// No description provided for @supplier.
  ///
  /// In ar, this message translates to:
  /// **'مورد'**
  String get supplier;

  /// No description provided for @admin.
  ///
  /// In ar, this message translates to:
  /// **'مدير المنصة'**
  String get admin;

  /// No description provided for @myProfile.
  ///
  /// In ar, this message translates to:
  /// **'ملفي المهني'**
  String get myProfile;

  /// No description provided for @profileCompleteness.
  ///
  /// In ar, this message translates to:
  /// **'اكتمال الملف'**
  String get profileCompleteness;

  /// No description provided for @headline.
  ///
  /// In ar, this message translates to:
  /// **'المسمى الوظيفي المطلوب'**
  String get headline;

  /// No description provided for @aboutYou.
  ///
  /// In ar, this message translates to:
  /// **'نبذة عنك'**
  String get aboutYou;

  /// No description provided for @skills.
  ///
  /// In ar, this message translates to:
  /// **'المهارات'**
  String get skills;

  /// No description provided for @skillHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المهارة ثم اضغط إضافة'**
  String get skillHint;

  /// No description provided for @add.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get add;

  /// No description provided for @experienceYears.
  ///
  /// In ar, this message translates to:
  /// **'سنوات الخبرة'**
  String get experienceYears;

  /// No description provided for @expectedSalary.
  ///
  /// In ar, this message translates to:
  /// **'الراتب المتوقع (جنيه)'**
  String get expectedSalary;

  /// No description provided for @availability.
  ///
  /// In ar, this message translates to:
  /// **'الجاهزية للعمل'**
  String get availability;

  /// No description provided for @availableImmediate.
  ///
  /// In ar, this message translates to:
  /// **'فوراً'**
  String get availableImmediate;

  /// No description provided for @availableTwoWeeks.
  ///
  /// In ar, this message translates to:
  /// **'خلال أسبوعين'**
  String get availableTwoWeeks;

  /// No description provided for @availableMonth.
  ///
  /// In ar, this message translates to:
  /// **'خلال شهر'**
  String get availableMonth;

  /// No description provided for @employmentType.
  ///
  /// In ar, this message translates to:
  /// **'نوع العمل'**
  String get employmentType;

  /// No description provided for @fullTime.
  ///
  /// In ar, this message translates to:
  /// **'دوام كامل'**
  String get fullTime;

  /// No description provided for @partTime.
  ///
  /// In ar, this message translates to:
  /// **'دوام جزئي'**
  String get partTime;

  /// No description provided for @shiftWork.
  ///
  /// In ar, this message translates to:
  /// **'شيفتات'**
  String get shiftWork;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ'**
  String get saved;

  /// No description provided for @profilePhoto.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الشخصية'**
  String get profilePhoto;

  /// No description provided for @avatarRequired.
  ///
  /// In ar, this message translates to:
  /// **'مطلوبة — لن تتمكن من التقديم على الوظائف بدونها.'**
  String get avatarRequired;

  /// No description provided for @avatarSaved.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الشخصية محفوظة'**
  String get avatarSaved;

  /// No description provided for @addPhoto.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صورة'**
  String get addPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الصورة'**
  String get changePhoto;

  /// No description provided for @avatarTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصورة أكبر من 2 ميجابايت.'**
  String get avatarTooLarge;

  /// No description provided for @avatarWrongType.
  ///
  /// In ar, this message translates to:
  /// **'الصور المقبولة: JPG أو PNG أو WebP.'**
  String get avatarWrongType;

  /// No description provided for @editAccount.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الحساب'**
  String get editAccount;

  /// No description provided for @accountDetails.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الحساب'**
  String get accountDetails;

  /// No description provided for @businessNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المطعم/المورد'**
  String get businessNameLabel;

  /// No description provided for @ownerNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المسؤول'**
  String get ownerNameLabel;

  /// No description provided for @changeCover.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الغلاف'**
  String get changeCover;

  /// No description provided for @coverPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة الغلاف'**
  String get coverPhoto;

  /// No description provided for @coverSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث صورة الغلاف'**
  String get coverSaved;

  /// No description provided for @coverTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم صورة الغلاف أكبر من 4 ميجابايت.'**
  String get coverTooLarge;

  /// No description provided for @applyNeedsAvatar.
  ///
  /// In ar, this message translates to:
  /// **'أضف صورة شخصية أولاً لتتمكن من التقديم.'**
  String get applyNeedsAvatar;

  /// No description provided for @cvSection.
  ///
  /// In ar, this message translates to:
  /// **'السيرة الذاتية'**
  String get cvSection;

  /// No description provided for @uploadCv.
  ///
  /// In ar, this message translates to:
  /// **'رفع السيرة الذاتية'**
  String get uploadCv;

  /// No description provided for @replaceCv.
  ///
  /// In ar, this message translates to:
  /// **'استبدال السيرة الذاتية'**
  String get replaceCv;

  /// No description provided for @cvMissing.
  ///
  /// In ar, this message translates to:
  /// **'لم ترفع سيرتك الذاتية بعد. المطاعم لا تستطيع رؤية ملفك بدونها.'**
  String get cvMissing;

  /// No description provided for @cvUploaded.
  ///
  /// In ar, this message translates to:
  /// **'تم رفع السيرة الذاتية'**
  String get cvUploaded;

  /// No description provided for @cvTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم الملف أكبر من 5 ميجابايت.'**
  String get cvTooLarge;

  /// No description provided for @cvWrongType.
  ///
  /// In ar, this message translates to:
  /// **'الملفات المقبولة: PDF أو Word فقط.'**
  String get cvWrongType;

  /// No description provided for @cvOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح الملف على هذا الجهاز.'**
  String get cvOpenFailed;

  /// No description provided for @openCv.
  ///
  /// In ar, this message translates to:
  /// **'فتح السيرة الذاتية'**
  String get openCv;

  /// No description provided for @downloadCv.
  ///
  /// In ar, this message translates to:
  /// **'تحميل السيرة الذاتية'**
  String get downloadCv;

  /// No description provided for @cvUploadedAt.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الرفع'**
  String get cvUploadedAt;

  /// No description provided for @apply.
  ///
  /// In ar, this message translates to:
  /// **'تقديم على العمل'**
  String get apply;

  /// No description provided for @applied.
  ///
  /// In ar, this message translates to:
  /// **'تم التقديم على هذه الوظيفة'**
  String get applied;

  /// No description provided for @coverNote.
  ///
  /// In ar, this message translates to:
  /// **'رسالة قصيرة (اختياري)'**
  String get coverNote;

  /// No description provided for @coverNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سطرين يوضحان لماذا أنت مناسب.'**
  String get coverNoteHint;

  /// No description provided for @applyConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد التقديم'**
  String get applyConfirmTitle;

  /// No description provided for @applyConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إرسال ملفك وسيرتك الذاتية إلى المطعم.'**
  String get applyConfirmBody;

  /// No description provided for @confirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @applyNeedsCv.
  ///
  /// In ar, this message translates to:
  /// **'ارفع سيرتك الذاتية أولاً لتتمكن من التقديم.'**
  String get applyNeedsCv;

  /// No description provided for @applyNeedsProfile.
  ///
  /// In ar, this message translates to:
  /// **'أكمل ملفك الشخصي لتتمكن من التقديم.'**
  String get applyNeedsProfile;

  /// No description provided for @goToProfile.
  ///
  /// In ar, this message translates to:
  /// **'إلى ملفي المهني'**
  String get goToProfile;

  /// No description provided for @allCategories.
  ///
  /// In ar, this message translates to:
  /// **'كل الأقسام'**
  String get allCategories;

  /// No description provided for @searchJobsHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالوظيفة أو اسم المطعم'**
  String get searchJobsHint;

  /// No description provided for @jobAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن الوظيفة'**
  String get jobAbout;

  /// No description provided for @jobSalary.
  ///
  /// In ar, this message translates to:
  /// **'الراتب'**
  String get jobSalary;

  /// No description provided for @jobVacancies.
  ///
  /// In ar, this message translates to:
  /// **'عدد المطلوب'**
  String get jobVacancies;

  /// No description provided for @jobDeadline.
  ///
  /// In ar, this message translates to:
  /// **'آخر موعد للتقديم'**
  String get jobDeadline;

  /// No description provided for @jobRequirements.
  ///
  /// In ar, this message translates to:
  /// **'المتطلبات'**
  String get jobRequirements;

  /// No description provided for @jobCvRequired.
  ///
  /// In ar, this message translates to:
  /// **'السيرة الذاتية مطلوبة'**
  String get jobCvRequired;

  /// No description provided for @noSearchResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وظائف مطابقة'**
  String get noSearchResults;

  /// No description provided for @noSearchResultsBody.
  ///
  /// In ar, this message translates to:
  /// **'جرّب قسماً آخر أو كلمة بحث مختلفة.'**
  String get noSearchResultsBody;

  /// No description provided for @statusSubmitted.
  ///
  /// In ar, this message translates to:
  /// **'تم الإرسال'**
  String get statusSubmitted;

  /// No description provided for @statusUnderReview.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get statusUnderReview;

  /// No description provided for @statusShortlisted.
  ///
  /// In ar, this message translates to:
  /// **'القائمة المختصرة'**
  String get statusShortlisted;

  /// No description provided for @statusInterview.
  ///
  /// In ar, this message translates to:
  /// **'مقابلة مجدولة'**
  String get statusInterview;

  /// No description provided for @statusAccepted.
  ///
  /// In ar, this message translates to:
  /// **'مقبول'**
  String get statusAccepted;

  /// No description provided for @statusRejected.
  ///
  /// In ar, this message translates to:
  /// **'مرفوض'**
  String get statusRejected;

  /// No description provided for @statusWithdrawn.
  ///
  /// In ar, this message translates to:
  /// **'مسحوب'**
  String get statusWithdrawn;

  /// No description provided for @withdraw.
  ///
  /// In ar, this message translates to:
  /// **'سحب الطلب'**
  String get withdraw;

  /// No description provided for @withdrawConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد سحب هذا الطلب؟'**
  String get withdrawConfirm;

  /// No description provided for @noApplications.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات بعد'**
  String get noApplications;

  /// No description provided for @noApplicationsBody.
  ///
  /// In ar, this message translates to:
  /// **'قدّم على وظيفة وسيظهر طلبك هنا مع حالته.'**
  String get noApplicationsBody;

  /// No description provided for @applicant.
  ///
  /// In ar, this message translates to:
  /// **'المتقدم'**
  String get applicant;

  /// No description provided for @applicantsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد متقدمون بعد'**
  String get applicantsEmpty;

  /// No description provided for @applicantsEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'عندما يتقدم أحد على وظائفك سيظهر هنا مع سيرته الذاتية.'**
  String get applicantsEmptyBody;

  /// No description provided for @newApplicants.
  ///
  /// In ar, this message translates to:
  /// **'طلبات جديدة'**
  String get newApplicants;

  /// No description provided for @viewApplicant.
  ///
  /// In ar, this message translates to:
  /// **'عرض المتقدم'**
  String get viewApplicant;

  /// No description provided for @candidateCv.
  ///
  /// In ar, this message translates to:
  /// **'سيرة المتقدم'**
  String get candidateCv;

  /// No description provided for @experienceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخبرة'**
  String get experienceLabel;

  /// No description provided for @yearsUnit.
  ///
  /// In ar, this message translates to:
  /// **'سنوات'**
  String get yearsUnit;

  /// No description provided for @openJob.
  ///
  /// In ar, this message translates to:
  /// **'الوظيفة'**
  String get openJob;

  /// No description provided for @appliedAt.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التقديم'**
  String get appliedAt;

  /// No description provided for @appearance.
  ///
  /// In ar, this message translates to:
  /// **'المظهر'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In ar, this message translates to:
  /// **'النظام'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ar, this message translates to:
  /// **'فاتح'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ar, this message translates to:
  /// **'غامق'**
  String get themeDark;

  /// No description provided for @emailLabel.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get emailLabel;

  /// No description provided for @emailInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل بريد إلكتروني صحيح'**
  String get emailInvalid;

  /// No description provided for @continueWithGoogle.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة بحساب جوجل'**
  String get continueWithGoogle;

  /// No description provided for @orDivider.
  ///
  /// In ar, this message translates to:
  /// **'أو'**
  String get orDivider;

  /// No description provided for @googleSignInFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الدخول بجوجل. حاول مرة أخرى.'**
  String get googleSignInFailed;

  /// No description provided for @myJobs.
  ///
  /// In ar, this message translates to:
  /// **'وظائفي'**
  String get myJobs;

  /// No description provided for @myJobsBody.
  ///
  /// In ar, this message translates to:
  /// **'كل الوظائف اللي نشرتها، مع عدد المتقدمين وحالتها.'**
  String get myJobsBody;

  /// No description provided for @postJob.
  ///
  /// In ar, this message translates to:
  /// **'نشر وظيفة'**
  String get postJob;

  /// No description provided for @jobTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'المسمى الوظيفي'**
  String get jobTitleLabel;

  /// No description provided for @jobDescriptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'وصف الوظيفة'**
  String get jobDescriptionLabel;

  /// No description provided for @requirementsLabel.
  ///
  /// In ar, this message translates to:
  /// **'المتطلبات'**
  String get requirementsLabel;

  /// No description provided for @workLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'مكان العمل'**
  String get workLocationLabel;

  /// No description provided for @workingHoursLabel.
  ///
  /// In ar, this message translates to:
  /// **'ساعات العمل'**
  String get workingHoursLabel;

  /// No description provided for @shiftDetailsLabel.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الوردية'**
  String get shiftDetailsLabel;

  /// No description provided for @minExperienceLabel.
  ///
  /// In ar, this message translates to:
  /// **'سنوات الخبرة'**
  String get minExperienceLabel;

  /// No description provided for @minAgeLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأدنى للعمر'**
  String get minAgeLabel;

  /// No description provided for @maxAgeLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأقصى للعمر'**
  String get maxAgeLabel;

  /// No description provided for @salaryTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع الراتب'**
  String get salaryTypeLabel;

  /// No description provided for @salaryFixed.
  ///
  /// In ar, this message translates to:
  /// **'راتب ثابت'**
  String get salaryFixed;

  /// No description provided for @salaryNegotiable.
  ///
  /// In ar, this message translates to:
  /// **'قابل للتفاوض'**
  String get salaryNegotiable;

  /// No description provided for @salaryExperience.
  ///
  /// In ar, this message translates to:
  /// **'حسب الخبرة'**
  String get salaryExperience;

  /// No description provided for @salaryFrom.
  ///
  /// In ar, this message translates to:
  /// **'من'**
  String get salaryFrom;

  /// No description provided for @salaryTo.
  ///
  /// In ar, this message translates to:
  /// **'إلى'**
  String get salaryTo;

  /// No description provided for @vacanciesLabel.
  ///
  /// In ar, this message translates to:
  /// **'عدد الموظفين المطلوبين'**
  String get vacanciesLabel;

  /// No description provided for @contactNumberLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم التواصل'**
  String get contactNumberLabel;

  /// No description provided for @skillsLabel.
  ///
  /// In ar, this message translates to:
  /// **'المهارات المطلوبة'**
  String get skillsLabel;

  /// No description provided for @workTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نظام العمل'**
  String get workTypeLabel;

  /// No description provided for @publishNow.
  ///
  /// In ar, this message translates to:
  /// **'نشر الوظيفة'**
  String get publishNow;

  /// No description provided for @saveDraft.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كمسودة'**
  String get saveDraft;

  /// No description provided for @jobSavedDraft.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظت كمسودة'**
  String get jobSavedDraft;

  /// No description provided for @jobPublishedMsg.
  ///
  /// In ar, this message translates to:
  /// **'تم نشر الوظيفة'**
  String get jobPublishedMsg;

  /// No description provided for @jobClosedMsg.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق استقبال الطلبات'**
  String get jobClosedMsg;

  /// No description provided for @jobArchivedMsg.
  ///
  /// In ar, this message translates to:
  /// **'تم أرشفة الإعلان'**
  String get jobArchivedMsg;

  /// No description provided for @jobDuplicatedMsg.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ الإعلان كمسودة'**
  String get jobDuplicatedMsg;

  /// No description provided for @viewApplicants.
  ///
  /// In ar, this message translates to:
  /// **'عرض المتقدمين'**
  String get viewApplicants;

  /// No description provided for @editJob.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get editJob;

  /// No description provided for @closeJob.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق الاستقبال'**
  String get closeJob;

  /// No description provided for @archiveJob.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة'**
  String get archiveJob;

  /// No description provided for @duplicateJob.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الإعلان'**
  String get duplicateJob;

  /// No description provided for @jobLockedTitle.
  ///
  /// In ar, this message translates to:
  /// **'البيانات الأساسية مقفولة'**
  String get jobLockedTitle;

  /// No description provided for @jobLockedBody.
  ///
  /// In ar, this message translates to:
  /// **'فيه متقدمين على الإعلان، فمش ممكن نعدّل بياناته الأساسية. أغلق الإعلان وانشر نسخة جديدة.'**
  String get jobLockedBody;

  /// No description provided for @jobStatusDraft.
  ///
  /// In ar, this message translates to:
  /// **'مسودة'**
  String get jobStatusDraft;

  /// No description provided for @jobStatusPublished.
  ///
  /// In ar, this message translates to:
  /// **'منشورة'**
  String get jobStatusPublished;

  /// No description provided for @jobStatusClosed.
  ///
  /// In ar, this message translates to:
  /// **'مغلقة'**
  String get jobStatusClosed;

  /// No description provided for @jobStatusArchived.
  ///
  /// In ar, this message translates to:
  /// **'مؤرشفة'**
  String get jobStatusArchived;

  /// No description provided for @jobStatusExpired.
  ///
  /// In ar, this message translates to:
  /// **'منتهية'**
  String get jobStatusExpired;

  /// No description provided for @applicantsCount.
  ///
  /// In ar, this message translates to:
  /// **'متقدم'**
  String get applicantsCount;

  /// No description provided for @newApplicantsCount.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get newApplicantsCount;

  /// No description provided for @statusNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get statusNew;

  /// No description provided for @statusContacted.
  ///
  /// In ar, this message translates to:
  /// **'تم التواصل'**
  String get statusContacted;

  /// No description provided for @changeStatus.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الحالة'**
  String get changeStatus;

  /// No description provided for @markUnderReview.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get markUnderReview;

  /// No description provided for @markContacted.
  ///
  /// In ar, this message translates to:
  /// **'تم التواصل'**
  String get markContacted;

  /// No description provided for @markAccepted.
  ///
  /// In ar, this message translates to:
  /// **'قبول'**
  String get markAccepted;

  /// No description provided for @markRejected.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get markRejected;

  /// No description provided for @applicantAge.
  ///
  /// In ar, this message translates to:
  /// **'السن'**
  String get applicantAge;

  /// No description provided for @applicantEducation.
  ///
  /// In ar, this message translates to:
  /// **'المؤهل الدراسي'**
  String get applicantEducation;

  /// No description provided for @applicantLocation.
  ///
  /// In ar, this message translates to:
  /// **'محل الإقامة'**
  String get applicantLocation;

  /// No description provided for @statusUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث الحالة'**
  String get statusUpdated;

  /// No description provided for @noJobsYet.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وظائف لسه'**
  String get noJobsYet;

  /// No description provided for @noJobsYetBody.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بنشر أول وظيفة عشان تستقبل طلبات.'**
  String get noJobsYetBody;

  /// No description provided for @filterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get filterAll;

  /// No description provided for @myProducts.
  ///
  /// In ar, this message translates to:
  /// **'منتجاتي'**
  String get myProducts;

  /// No description provided for @addProduct.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج'**
  String get addProduct;

  /// No description provided for @editProduct.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المنتج'**
  String get editProduct;

  /// No description provided for @productName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المنتج'**
  String get productName;

  /// No description provided for @productDescription.
  ///
  /// In ar, this message translates to:
  /// **'وصف المنتج'**
  String get productDescription;

  /// No description provided for @productPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get productPrice;

  /// No description provided for @productUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة البيع'**
  String get productUnit;

  /// No description provided for @productCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get productCategory;

  /// No description provided for @available.
  ///
  /// In ar, this message translates to:
  /// **'متوفر'**
  String get available;

  /// No description provided for @outOfStock.
  ///
  /// In ar, this message translates to:
  /// **'غير متوفر'**
  String get outOfStock;

  /// No description provided for @hideProduct.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف العرض'**
  String get hideProduct;

  /// No description provided for @restoreProduct.
  ///
  /// In ar, this message translates to:
  /// **'إعادة العرض'**
  String get restoreProduct;

  /// No description provided for @noProducts.
  ///
  /// In ar, this message translates to:
  /// **'مفيش منتجات'**
  String get noProducts;

  /// No description provided for @noProductsBody.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أول منتج بسعره عشان المطاعم تشوفه.'**
  String get noProductsBody;

  /// No description provided for @lastUpdated.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث'**
  String get lastUpdated;

  /// No description provided for @productSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ المنتج'**
  String get productSaved;

  /// No description provided for @minOrder.
  ///
  /// In ar, this message translates to:
  /// **'أقل كمية'**
  String get minOrder;

  /// No description provided for @unitKg.
  ///
  /// In ar, this message translates to:
  /// **'كيلو'**
  String get unitKg;

  /// No description provided for @unitLiter.
  ///
  /// In ar, this message translates to:
  /// **'لتر'**
  String get unitLiter;

  /// No description provided for @unitPiece.
  ///
  /// In ar, this message translates to:
  /// **'قطعة'**
  String get unitPiece;

  /// No description provided for @unitPack.
  ///
  /// In ar, this message translates to:
  /// **'عبوة'**
  String get unitPack;

  /// No description provided for @unitBox.
  ///
  /// In ar, this message translates to:
  /// **'كرتونة صغيرة'**
  String get unitBox;

  /// No description provided for @unitCarton.
  ///
  /// In ar, this message translates to:
  /// **'كرتونة'**
  String get unitCarton;

  /// No description provided for @unitSack.
  ///
  /// In ar, this message translates to:
  /// **'شيكارة'**
  String get unitSack;

  /// No description provided for @unitDozen.
  ///
  /// In ar, this message translates to:
  /// **'دستة'**
  String get unitDozen;

  /// No description provided for @suppliersTitle.
  ///
  /// In ar, this message translates to:
  /// **'دليل الموردين'**
  String get suppliersTitle;

  /// No description provided for @suppliersBody.
  ///
  /// In ar, this message translates to:
  /// **'موردين أغذية ومستلزمات ومعدات للمطاعم والكافيهات.'**
  String get suppliersBody;

  /// No description provided for @searchSuppliersHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم المورد أو المنتج'**
  String get searchSuppliersHint;

  /// No description provided for @verifiedBadge.
  ///
  /// In ar, this message translates to:
  /// **'موثّق'**
  String get verifiedBadge;

  /// No description provided for @pendingVerificationBadge.
  ///
  /// In ar, this message translates to:
  /// **'قيد التوثيق'**
  String get pendingVerificationBadge;

  /// No description provided for @supplierProductsCountOne.
  ///
  /// In ar, this message translates to:
  /// **'منتج واحد'**
  String get supplierProductsCountOne;

  /// No description provided for @supplierProductsCount.
  ///
  /// In ar, this message translates to:
  /// **'منتجات'**
  String get supplierProductsCount;

  /// No description provided for @viewSupplier.
  ///
  /// In ar, this message translates to:
  /// **'عرض المورد'**
  String get viewSupplier;

  /// No description provided for @suppliersEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش موردين مطابقين للبحث'**
  String get suppliersEmpty;

  /// No description provided for @supplierProfile.
  ///
  /// In ar, this message translates to:
  /// **'ملف المورد'**
  String get supplierProfile;

  /// No description provided for @aboutSupplier.
  ///
  /// In ar, this message translates to:
  /// **'عن المورد'**
  String get aboutSupplier;

  /// No description provided for @categoriesLabel.
  ///
  /// In ar, this message translates to:
  /// **'التصنيفات'**
  String get categoriesLabel;

  /// No description provided for @businessHoursLabel.
  ///
  /// In ar, this message translates to:
  /// **'ساعات العمل'**
  String get businessHoursLabel;

  /// No description provided for @callNow.
  ///
  /// In ar, this message translates to:
  /// **'اتصال'**
  String get callNow;

  /// No description provided for @whatsapp.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get whatsapp;

  /// No description provided for @addressLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get addressLabel;

  /// No description provided for @productsAndEquipment.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات والمعدات'**
  String get productsAndEquipment;

  /// No description provided for @outOfStockLabel.
  ///
  /// In ar, this message translates to:
  /// **'غير متوفر'**
  String get outOfStockLabel;

  /// No description provided for @contactForPrice.
  ///
  /// In ar, this message translates to:
  /// **'اتفاق سعري'**
  String get contactForPrice;

  /// No description provided for @minOrderLabel.
  ///
  /// In ar, this message translates to:
  /// **'أقل كمية للطلب'**
  String get minOrderLabel;

  /// No description provided for @forSale.
  ///
  /// In ar, this message translates to:
  /// **'للبيع'**
  String get forSale;

  /// No description provided for @forRent.
  ///
  /// In ar, this message translates to:
  /// **'للإيجار'**
  String get forRent;

  /// No description provided for @saleAndRent.
  ///
  /// In ar, this message translates to:
  /// **'بيع وإيجار'**
  String get saleAndRent;

  /// No description provided for @negotiableLabel.
  ///
  /// In ar, this message translates to:
  /// **'قابل للتفاوض'**
  String get negotiableLabel;

  /// No description provided for @conditionNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get conditionNew;

  /// No description provided for @conditionUsed.
  ///
  /// In ar, this message translates to:
  /// **'مستعمل'**
  String get conditionUsed;

  /// No description provided for @conditionRefurbished.
  ///
  /// In ar, this message translates to:
  /// **'مجدد'**
  String get conditionRefurbished;

  /// No description provided for @brandLabel.
  ///
  /// In ar, this message translates to:
  /// **'الماركة'**
  String get brandLabel;

  /// No description provided for @modelLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموديل'**
  String get modelLabel;

  /// No description provided for @productDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المنتج'**
  String get productDetails;

  /// No description provided for @contactSupplier.
  ///
  /// In ar, this message translates to:
  /// **'تواصل مع المورد'**
  String get contactSupplier;

  /// No description provided for @viewsLabel.
  ///
  /// In ar, this message translates to:
  /// **'مشاهدة'**
  String get viewsLabel;

  /// No description provided for @quickActions.
  ///
  /// In ar, this message translates to:
  /// **'إجراءات سريعة'**
  String get quickActions;

  /// No description provided for @recentActivity.
  ///
  /// In ar, this message translates to:
  /// **'آخر الأنشطة'**
  String get recentActivity;

  /// No description provided for @noActivity.
  ///
  /// In ar, this message translates to:
  /// **'مفيش نشاط لحد الآن'**
  String get noActivity;

  /// No description provided for @pendingReviewKpi.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المراجعة'**
  String get pendingReviewKpi;

  /// No description provided for @newApplicantsKpi.
  ///
  /// In ar, this message translates to:
  /// **'متقدمين جدد'**
  String get newApplicantsKpi;

  /// No description provided for @subscriptionStatus.
  ///
  /// In ar, this message translates to:
  /// **'حالة الاشتراك'**
  String get subscriptionStatus;

  /// No description provided for @browseSuppliers.
  ///
  /// In ar, this message translates to:
  /// **'تصفح الموردين'**
  String get browseSuppliers;

  /// No description provided for @manageProfile.
  ///
  /// In ar, this message translates to:
  /// **'بيانات النشاط'**
  String get manageProfile;

  /// No description provided for @addNewJob.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وظيفة'**
  String get addNewJob;

  /// No description provided for @manageProducts.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المنتجات'**
  String get manageProducts;

  /// No description provided for @activeListings.
  ///
  /// In ar, this message translates to:
  /// **'إعلانات نشطة'**
  String get activeListings;

  /// No description provided for @productViews.
  ///
  /// In ar, this message translates to:
  /// **'مشاهدات المنتجات'**
  String get productViews;

  /// No description provided for @clearFilters.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get clearFilters;

  /// No description provided for @filterLabel.
  ///
  /// In ar, this message translates to:
  /// **'فلترة'**
  String get filterLabel;

  /// No description provided for @supplierNotFound.
  ///
  /// In ar, this message translates to:
  /// **'المورد غير موجود'**
  String get supplierNotFound;

  /// No description provided for @priceLabel.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get priceLabel;

  /// No description provided for @transactionTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع التعامل'**
  String get transactionTypeLabel;

  /// No description provided for @conditionFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'حالة المنتج'**
  String get conditionFieldLabel;

  /// No description provided for @dashboardWelcome.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا بك في لوحة إدارة مطعمك'**
  String get dashboardWelcome;

  /// No description provided for @supplierWelcome.
  ///
  /// In ar, this message translates to:
  /// **'مرحبًا بك في لوحة إدارة نشاطك التجاري'**
  String get supplierWelcome;

  /// No description provided for @suppliersUnit.
  ///
  /// In ar, this message translates to:
  /// **'مورد'**
  String get suppliersUnit;

  /// No description provided for @supplierUnitOne.
  ///
  /// In ar, this message translates to:
  /// **'مورد واحد'**
  String get supplierUnitOne;

  /// No description provided for @productUnitOne.
  ///
  /// In ar, this message translates to:
  /// **'منتج واحد'**
  String get productUnitOne;

  /// No description provided for @productCountUnit.
  ///
  /// In ar, this message translates to:
  /// **'منتج'**
  String get productCountUnit;

  /// No description provided for @productCountUnitOne.
  ///
  /// In ar, this message translates to:
  /// **'منتج واحد'**
  String get productCountUnitOne;

  /// No description provided for @importTitle.
  ///
  /// In ar, this message translates to:
  /// **'استيراد منتجات من Excel'**
  String get importTitle;

  /// No description provided for @importFromExcel.
  ///
  /// In ar, this message translates to:
  /// **'استيراد من Excel'**
  String get importFromExcel;

  /// No description provided for @importIntro.
  ///
  /// In ar, this message translates to:
  /// **'نزّل القالب، املأ صف لكل منتج، وارفعه هنا. أي صف فيه مشكلة بيترفض لوحده وباقي الصفوف بتتحفظ.'**
  String get importIntro;

  /// No description provided for @importTemplateNote.
  ///
  /// In ar, this message translates to:
  /// **'القالب فيه شيت تاني فيه شرح كل عمود والقيم المسموحة.'**
  String get importTemplateNote;

  /// No description provided for @downloadTemplate.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل قالب Excel'**
  String get downloadTemplate;

  /// No description provided for @importColumnsTitle.
  ///
  /// In ar, this message translates to:
  /// **'اعمدة الشيت المطلوبة'**
  String get importColumnsTitle;

  /// No description provided for @importColumnName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المنتج'**
  String get importColumnName;

  /// No description provided for @importColumnNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب · من حرفين إلى 120 حرف'**
  String get importColumnNameHint;

  /// No description provided for @importColumnCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get importColumnCategory;

  /// No description provided for @importColumnCategoryHint.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب · نفس اسم التصنيف من القائمة'**
  String get importColumnCategoryHint;

  /// No description provided for @importColumnUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة البيع'**
  String get importColumnUnit;

  /// No description provided for @importColumnUnitHint.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب · كجم / كرتونة / قطعة ...'**
  String get importColumnUnitHint;

  /// No description provided for @importColumnPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get importColumnPrice;

  /// No description provided for @importColumnPriceHint.
  ///
  /// In ar, this message translates to:
  /// **'رقم بالجنيه أو «اتفاق سعري» أو فاضي'**
  String get importColumnPriceHint;

  /// No description provided for @importColumnMinOrder.
  ///
  /// In ar, this message translates to:
  /// **'أقل كمية'**
  String get importColumnMinOrder;

  /// No description provided for @importColumnMinOrderHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري · الافتراضي 1'**
  String get importColumnMinOrderHint;

  /// No description provided for @importColumnAvailability.
  ///
  /// In ar, this message translates to:
  /// **'التوافر'**
  String get importColumnAvailability;

  /// No description provided for @importColumnAvailabilityHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري · متوفر / غير متوفر'**
  String get importColumnAvailabilityHint;

  /// No description provided for @importColumnDescription.
  ///
  /// In ar, this message translates to:
  /// **'الوصف'**
  String get importColumnDescription;

  /// No description provided for @importColumnDescriptionHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري · حتى 1000 حرف'**
  String get importColumnDescriptionHint;

  /// No description provided for @chooseFile.
  ///
  /// In ar, this message translates to:
  /// **'اختيار ملف Excel ورفعه'**
  String get chooseFile;

  /// No description provided for @importUploading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الرفع...'**
  String get importUploading;

  /// No description provided for @importDone.
  ///
  /// In ar, this message translates to:
  /// **'تم الاستيراد'**
  String get importDone;

  /// No description provided for @importResultTitle.
  ///
  /// In ar, this message translates to:
  /// **'نتيجة الاستيراد'**
  String get importResultTitle;

  /// No description provided for @importedCount.
  ///
  /// In ar, this message translates to:
  /// **'اتضاف'**
  String get importedCount;

  /// No description provided for @failedCount.
  ///
  /// In ar, this message translates to:
  /// **'صفوف فيها مشاكل'**
  String get failedCount;

  /// No description provided for @rowLabel.
  ///
  /// In ar, this message translates to:
  /// **'الصف'**
  String get rowLabel;

  /// No description provided for @importFileTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم الملف أكبر من 4 ميجابايت.'**
  String get importFileTooLarge;

  /// No description provided for @productImage.
  ///
  /// In ar, this message translates to:
  /// **'صورة المنتج (اختياري)'**
  String get productImage;

  /// No description provided for @chooseImage.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة'**
  String get chooseImage;

  /// No description provided for @removeImage.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصورة'**
  String get removeImage;

  /// No description provided for @imagePicked.
  ///
  /// In ar, this message translates to:
  /// **'تم اختيار الصورة'**
  String get imagePicked;

  /// No description provided for @imageUploadFailed.
  ///
  /// In ar, this message translates to:
  /// **'الصورة مرفوعة؟ المنتج اتحفظ بس الصورة مش اترفعت.'**
  String get imageUploadFailed;

  /// No description provided for @imageUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'الصورة لازم تكون JPG أو PNG أو WebP وأقل من 2 ميجابايت.'**
  String get imageUnsupported;

  /// No description provided for @adminPanel.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الإدارة'**
  String get adminPanel;

  /// No description provided for @adminOverview.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة'**
  String get adminOverview;

  /// No description provided for @adminAccountsTab.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات'**
  String get adminAccountsTab;

  /// No description provided for @adminBusinessesTab.
  ///
  /// In ar, this message translates to:
  /// **'الأنشطة'**
  String get adminBusinessesTab;

  /// No description provided for @adminLogsTab.
  ///
  /// In ar, this message translates to:
  /// **'العمليات'**
  String get adminLogsTab;

  /// No description provided for @adminLoginCta.
  ///
  /// In ar, this message translates to:
  /// **'دخول الإدارة'**
  String get adminLoginCta;

  /// No description provided for @adminSearchAccounts.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الرقم أو الإيميل'**
  String get adminSearchAccounts;

  /// No description provided for @adminSearchBusinesses.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم النشاط أو الرقم'**
  String get adminSearchBusinesses;

  /// No description provided for @adminFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get adminFilterAll;

  /// No description provided for @adminFreelancer.
  ///
  /// In ar, this message translates to:
  /// **'باحث'**
  String get adminFreelancer;

  /// No description provided for @adminRestaurant.
  ///
  /// In ar, this message translates to:
  /// **'مطعم'**
  String get adminRestaurant;

  /// No description provided for @adminSupplier.
  ///
  /// In ar, this message translates to:
  /// **'مورد'**
  String get adminSupplier;

  /// No description provided for @adminActive.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get adminActive;

  /// No description provided for @adminSuspended.
  ///
  /// In ar, this message translates to:
  /// **'موقوف'**
  String get adminSuspended;

  /// No description provided for @adminInvited.
  ///
  /// In ar, this message translates to:
  /// **'دعوة معلّقة'**
  String get adminInvited;

  /// No description provided for @adminSuspend.
  ///
  /// In ar, this message translates to:
  /// **'تعليق الحساب'**
  String get adminSuspend;

  /// No description provided for @adminReactivate.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الحساب'**
  String get adminReactivate;

  /// No description provided for @adminSuspendedDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تعليق الحساب وإنهاء جلساته.'**
  String get adminSuspendedDone;

  /// No description provided for @adminReactivatedDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تفعيل الحساب.'**
  String get adminReactivatedDone;

  /// No description provided for @adminVerified.
  ///
  /// In ar, this message translates to:
  /// **'موثّق'**
  String get adminVerified;

  /// No description provided for @adminPending.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get adminPending;

  /// No description provided for @adminUnverified.
  ///
  /// In ar, this message translates to:
  /// **'غير موثّق'**
  String get adminUnverified;

  /// No description provided for @adminVerificationUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث حالة التوثيق.'**
  String get adminVerificationUpdated;

  /// No description provided for @adminKpiAccounts.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الحسابات'**
  String get adminKpiAccounts;

  /// No description provided for @adminKpiFreelancers.
  ///
  /// In ar, this message translates to:
  /// **'باحثون'**
  String get adminKpiFreelancers;

  /// No description provided for @adminKpiRestaurants.
  ///
  /// In ar, this message translates to:
  /// **'مطاعم'**
  String get adminKpiRestaurants;

  /// No description provided for @adminKpiSuppliers.
  ///
  /// In ar, this message translates to:
  /// **'موردون'**
  String get adminKpiSuppliers;

  /// No description provided for @adminKpiSuspended.
  ///
  /// In ar, this message translates to:
  /// **'موقوفة'**
  String get adminKpiSuspended;

  /// No description provided for @adminKpiVerified.
  ///
  /// In ar, this message translates to:
  /// **'أنشطة موثّقة'**
  String get adminKpiVerified;

  /// No description provided for @adminKpiPendingVerification.
  ///
  /// In ar, this message translates to:
  /// **'توثيق معلّق'**
  String get adminKpiPendingVerification;

  /// No description provided for @adminKpiJobs.
  ///
  /// In ar, this message translates to:
  /// **'وظائف منشورة'**
  String get adminKpiJobs;

  /// No description provided for @adminKpiProducts.
  ///
  /// In ar, this message translates to:
  /// **'منتجات منشورة'**
  String get adminKpiProducts;

  /// No description provided for @adminKpiApplications.
  ///
  /// In ar, this message translates to:
  /// **'طلبات تقديم'**
  String get adminKpiApplications;

  /// No description provided for @adminKpiSubscriptions.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات نشطة'**
  String get adminKpiSubscriptions;

  /// No description provided for @adminKpiExpiring.
  ///
  /// In ar, this message translates to:
  /// **'قرب الانتهاء'**
  String get adminKpiExpiring;

  /// No description provided for @adminRecentActivity.
  ///
  /// In ar, this message translates to:
  /// **'أحدث العمليات'**
  String get adminRecentActivity;

  /// No description provided for @adminAccountsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حسابات مطابقة.'**
  String get adminAccountsEmpty;

  /// No description provided for @adminBusinessesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أنشطة مطابقة.'**
  String get adminBusinessesEmpty;

  /// No description provided for @adminLogsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش عمليات مسجّلة.'**
  String get adminLogsEmpty;

  /// No description provided for @adminOwner.
  ///
  /// In ar, this message translates to:
  /// **'المالك'**
  String get adminOwner;

  /// No description provided for @adminPhone.
  ///
  /// In ar, this message translates to:
  /// **'الرقم'**
  String get adminPhone;

  /// No description provided for @adminBusiness.
  ///
  /// In ar, this message translates to:
  /// **'النشاط'**
  String get adminBusiness;

  /// No description provided for @adminActionAccountSuspended.
  ///
  /// In ar, this message translates to:
  /// **'تعليق حساب'**
  String get adminActionAccountSuspended;

  /// No description provided for @adminActionAccountReactivated.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل حساب'**
  String get adminActionAccountReactivated;

  /// No description provided for @adminActionVerification.
  ///
  /// In ar, this message translates to:
  /// **'تحديث توثيق'**
  String get adminActionVerification;

  /// No description provided for @adminActionOther.
  ///
  /// In ar, this message translates to:
  /// **'إجراء آخر'**
  String get adminActionOther;

  /// No description provided for @adminLoginNote.
  ///
  /// In ar, this message translates to:
  /// **'الدخول مخصص لفريق المنصة.'**
  String get adminLoginNote;

  /// No description provided for @adminWrongAccount.
  ///
  /// In ar, this message translates to:
  /// **'هذا التطبيق مخصص لفريق المنصة. سجّل الدخول بحساب إداري.'**
  String get adminWrongAccount;

  /// No description provided for @adminAppName.
  ///
  /// In ar, this message translates to:
  /// **'تظبيطه إدارة'**
  String get adminAppName;

  /// No description provided for @adminAccountInPartnerApp.
  ///
  /// In ar, this message translates to:
  /// **'هذا حساب إداري — استخدم تطبيق «تظبيطه إدارة» للدخول.'**
  String get adminAccountInPartnerApp;

  /// No description provided for @adminNewAccount.
  ///
  /// In ar, this message translates to:
  /// **'حساب جديد'**
  String get adminNewAccount;

  /// No description provided for @adminNewAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب نشاط'**
  String get adminNewAccountTitle;

  /// No description provided for @adminNewAccountIntro.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حساب المطعم أو الكافيه أو المورد، والحساب يشتغل فورًا من غير رسالة تحقق — سلّم الإيميل والباسورد للعميل على طول.'**
  String get adminNewAccountIntro;

  /// No description provided for @adminBusinessKind.
  ///
  /// In ar, this message translates to:
  /// **'نوع النشاط'**
  String get adminBusinessKind;

  /// No description provided for @adminKindRestaurant.
  ///
  /// In ar, this message translates to:
  /// **'مطعم'**
  String get adminKindRestaurant;

  /// No description provided for @adminKindCafe.
  ///
  /// In ar, this message translates to:
  /// **'كافيه'**
  String get adminKindCafe;

  /// No description provided for @adminKindSupplier.
  ///
  /// In ar, this message translates to:
  /// **'مورد'**
  String get adminKindSupplier;

  /// No description provided for @adminTradeName.
  ///
  /// In ar, this message translates to:
  /// **'اسم النشاط'**
  String get adminTradeName;

  /// No description provided for @adminTradeNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: مطعم الأصيل'**
  String get adminTradeNameHint;

  /// No description provided for @adminLegalName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم القانوني (اختياري)'**
  String get adminLegalName;

  /// No description provided for @adminAddress.
  ///
  /// In ar, this message translates to:
  /// **'العنوان (اختياري)'**
  String get adminAddress;

  /// No description provided for @adminOwnerSection.
  ///
  /// In ar, this message translates to:
  /// **'بيانات المسؤول عن الحساب'**
  String get adminOwnerSection;

  /// No description provided for @adminOwnerName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المسؤول'**
  String get adminOwnerName;

  /// No description provided for @adminOwnerEmail.
  ///
  /// In ar, this message translates to:
  /// **'الإيميل'**
  String get adminOwnerEmail;

  /// No description provided for @adminOwnerEmailHint.
  ///
  /// In ar, this message translates to:
  /// **'هو اللي هيدخل بيه العميل'**
  String get adminOwnerEmailHint;

  /// No description provided for @adminPasswordPolicy.
  ///
  /// In ar, this message translates to:
  /// **'8 أحرف على الأقل وفيها حرف ورقم.'**
  String get adminPasswordPolicy;

  /// No description provided for @adminGeneratePassword.
  ///
  /// In ar, this message translates to:
  /// **'توليد'**
  String get adminGeneratePassword;

  /// No description provided for @adminShowPassword.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة المرور'**
  String get adminShowPassword;

  /// No description provided for @adminHidePassword.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء كلمة المرور'**
  String get adminHidePassword;

  /// No description provided for @adminCreateAccount.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء الحساب'**
  String get adminCreateAccount;

  /// No description provided for @adminCreateAccountDone.
  ///
  /// In ar, this message translates to:
  /// **'اتعمل الحساب'**
  String get adminCreateAccountDone;

  /// No description provided for @adminCredentialsTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الدخول'**
  String get adminCredentialsTitle;

  /// No description provided for @adminCredentialsNote.
  ///
  /// In ar, this message translates to:
  /// **'سلّم البيانات دي للعميل. يدخل بيها فورًا من تطبيق «تظبيطه» — من غير أي خطوة تفعيل.'**
  String get adminCredentialsNote;

  /// No description provided for @adminCopyAll.
  ///
  /// In ar, this message translates to:
  /// **'نسخ كل البيانات'**
  String get adminCopyAll;

  /// No description provided for @adminCopied.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخت البيانات'**
  String get adminCopied;

  /// No description provided for @adminAccountId.
  ///
  /// In ar, this message translates to:
  /// **'معرف الحساب'**
  String get adminAccountId;

  /// No description provided for @adminCreateAnother.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب تاني'**
  String get adminCreateAnother;

  /// No description provided for @adminBackToAccounts.
  ///
  /// In ar, this message translates to:
  /// **'رجوع للحسابات'**
  String get adminBackToAccounts;

  /// No description provided for @adminFieldRequired.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الحقل ده'**
  String get adminFieldRequired;

  /// No description provided for @adminInvalidEmail.
  ///
  /// In ar, this message translates to:
  /// **'إيميل غير صالح'**
  String get adminInvalidEmail;

  /// No description provided for @adminInvalidPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم موبايل مصري غير صالح'**
  String get adminInvalidPhone;

  /// No description provided for @adminPasswordWeak.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور لازم 8 أحرف على الأقل، وفيها حرف ورقم.'**
  String get adminPasswordWeak;

  /// No description provided for @adminLoginWith.
  ///
  /// In ar, this message translates to:
  /// **'الدخول من تطبيق «تظبيطه»'**
  String get adminLoginWith;

  /// No description provided for @adminBusinessLabel.
  ///
  /// In ar, this message translates to:
  /// **'النشاط'**
  String get adminBusinessLabel;

  /// No description provided for @adminOwnerLabel.
  ///
  /// In ar, this message translates to:
  /// **'المسؤول'**
  String get adminOwnerLabel;

  /// No description provided for @adminLoginEmail.
  ///
  /// In ar, this message translates to:
  /// **'إيميل الدخول'**
  String get adminLoginEmail;

  /// No description provided for @adminLoginPhone.
  ///
  /// In ar, this message translates to:
  /// **'موبايل الدخول'**
  String get adminLoginPhone;

  /// No description provided for @adminCityTanta.
  ///
  /// In ar, this message translates to:
  /// **'طنطا'**
  String get adminCityTanta;

  /// No description provided for @adminCityMahalla.
  ///
  /// In ar, this message translates to:
  /// **'المحلة الكبرى'**
  String get adminCityMahalla;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
