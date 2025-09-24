import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' as intl;
import 'package:flutter_localizations/flutter_localizations.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  static const Iterable<LocalizationsDelegate<dynamic>> globalDelegates = <LocalizationsDelegate<dynamic>>[
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    delegate,
  ];

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_title': 'SpeedGo Driver',
      'welcome_to_speedgo': 'Welcome to SpeedGo',
      'ready_to_drive': 'Ready to start driving?',
      'speedgo_driver': 'SpeedGo Driver',
      'welcome_back': 'Welcome back!',
      'ready_pickup': 'Ready to pick up some rides?',
      'quick_actions': 'Quick Actions',
      'ride_requests': 'Ride Requests',
      'view_available_rides': 'View available rides',
      'my_rides': 'My Rides',
      'track_current_rides': 'Track your current rides',
      'todays_rides': "Today's Rides",
      'earnings': 'Earnings',
      'gps_only': 'GPS Only',
      'gps_active': 'Live GPS tracking active',
      'logout': 'Logout',
      'logout_confirm': 'Are you sure you want to logout?',
      'cancel': 'Cancel',
      'driver_profile': 'Driver Profile',
      'online_availability': 'Online Availability',
      'todays_deliveries': "Today's Deliveries",
      'no_deliveries_today': 'No deliveries yet today',
      'from': 'From',
      'to': 'To',
      'settings': 'Settings',
      'language': 'Language',
      'language_switched_en': 'Language switched to English',
      'language_switched_ar': 'Language switched to Arabic',
      'sign_in': 'Sign In',
      'phone_number': 'Phone Number',
      'password': 'Password',
      'pickup': 'Pickup',
      'dropoff': 'Dropoff',
      'scheduled': 'Scheduled',
      'accept': 'Accept',
      'reject': 'Reject',
      'accept_scheduled': 'Accept Scheduled',
      'loading_ride_requests': 'Loading ride requests...',
      'you_are_offline': 'You are offline. Switch online to see ride requests',
      'view_on_map': 'View on Map',
      'my_rides_title': 'My Rides',
      'loading_your_rides': 'Loading your rides...',
      'no_active_rides': 'No Active Rides',
    },
    'ar': {
      'app_title': 'سبييد جو - السائق',
      'welcome_to_speedgo': 'مرحباً بك في سبييد جو',
      'ready_to_drive': 'جاهز للانطلاق؟',
      'speedgo_driver': 'سبييد جو - السائق',
      'welcome_back': 'مرحباً بعودتك!',
      'ready_pickup': 'هل أنت مستعد لاستلام الطلبات؟',
      'quick_actions': 'إجراءات سريعة',
      'ride_requests': 'طلبات الركوب',
      'view_available_rides': 'عرض الطلبات المتاحة',
      'my_rides': 'رحلاتي',
      'track_current_rides': 'تتبع رحلاتك الحالية',
      'todays_rides': 'رحلات اليوم',
      'earnings': 'الأرباح',
      'gps_only': 'نظام تحديد الموقع فقط',
      'gps_active': 'تتبع GPS المباشر مفعّل',
      'logout': 'تسجيل الخروج',
      'logout_confirm': 'هل أنت متأكد أنك تريد تسجيل الخروج؟',
      'cancel': 'إلغاء',
      'driver_profile': 'ملف السائق',
      'online_availability': 'التوفر على الإنترنت',
      'todays_deliveries': 'تسليمات اليوم',
      'no_deliveries_today': 'لا توجد تسليمات اليوم',
      'from': 'من',
      'to': 'إلى',
      'settings': 'الإعدادات',
      'language': 'اللغة',
      'language_switched_en': 'تم تغيير اللغة إلى الإنجليزية',
      'language_switched_ar': 'تم تغيير اللغة إلى العربية',
      'sign_in': 'تسجيل الدخول',
      'phone_number': 'رقم الهاتف',
      'password': 'كلمة المرور',
      'pickup': 'نقطة الانطلاق',
      'dropoff': 'الوجهة',
      'scheduled': 'مجدولة',
      'accept': 'قبول',
      'reject': 'رفض',
      'accept_scheduled': 'قبول المجدول',
      'loading_ride_requests': 'جارٍ تحميل طلبات الركوب...',
      'you_are_offline': 'أنت غير متصل. فعّل التوفر لرؤية الطلبات',
      'view_on_map': 'عرض على الخريطة',
      'my_rides_title': 'رحلاتي',
      'loading_your_rides': 'جارٍ تحميل رحلاتك...',
      'no_active_rides': 'لا توجد رحلات نشطة',
    },
  };

  String t(String key) {
    final lang = locale.languageCode;
    final m = _localizedValues[lang] ?? _localizedValues['en']!;
    return m[key] ?? _localizedValues['en']![key] ?? key;
  }

  String formatNumber(num value) {
    final language = locale.languageCode;
    final format = intl.NumberFormat.decimalPattern(language);
    return format.format(value);
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'ar'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}


