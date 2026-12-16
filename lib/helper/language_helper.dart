import 'package:flutter/foundation.dart';

class LanguageHelper {
  static final ValueNotifier<String> currentLanguage = ValueNotifier<String>('English');

  // English
  static const Map<String, String> en = {
    'Dashboard': 'Dashboard',
    'Menu': 'Menu',
    'Team': 'Team',
    'Gift Distribution': 'Gift Distribution',
    'Attendance': 'Attendance',
    'Expenses': 'Expenses',
    'Leave': 'Leave',
    'PJP': 'PJP',
    'Remote Orders': 'Remote Orders',
    'Sync Locations': 'Sync Locations',
    'Meetings / Events': 'Meetings / Events',
    'History': 'History',
    'Orders': 'Orders',
    'Visits': 'Visits',
    'Logout': 'Logout',
    
    // Dashboard Specific
    'Welcome': 'Welcome',
    'Sales Targets': 'Sales Targets',
    'Target vs Achievement': 'Target vs Achievement',
    'Performance': 'Performance',
    'Visit Count Analysis': 'Visit Count Analysis',
    'Visit Summary': 'Visit Summary',
    'Visit Analysis': 'Visit Analysis',
    'Customer Visits': 'Customer Visits',
    'Customer': 'Customer',
    'IHB Visits': 'IHB Visits',
    'IHB': 'IHB',
    'Influencer Visits': 'Influencer Visits',
    'Influencer': 'Influencer',
    'Prospects': 'Prospects',
    'New Customer': 'New Customer',
    'Recent Customers': 'Recent Customers',
    'Top Influencers': 'Top Influencers',
    'No Data Available': 'No Data Available',
    'Target': 'Target',
    'Ach.': 'Ach.',
  };

  // Hindi
  static const Map<String, String> hi = {
    'Dashboard': 'डैशबोर्ड',
    'Menu': 'मेनू',
    'Team': 'टीम',
    'Gift Distribution': 'उपहार वितरण',
    'Attendance': 'उपस्थिति',
    'Expenses': 'खर्च',
    'Leave': 'छुट्टी',
    'PJP': 'PJP',
    'Remote Orders': 'रिमोट ऑर्डर',
    'Sync Locations': 'सिंक स्थान',
    'Meetings / Events': 'बैठकें / कार्यक्रम',
    'History': 'इतिहास',
    'Orders': 'ऑर्डर',
    'Visits': 'विज़िट',
    'Logout': 'लॉग आउट',
    
    // Dashboard Specific
    'Welcome': 'स्वागत है',
    'Sales Targets': 'बिक्री लक्ष्य',
    'Target vs Achievement': 'लक्ष्य बनाम उपलब्धि',
    'Performance': 'प्रदर्शन',
    'Visit Count Analysis': 'विज़िट गिनती विश्लेषण',
    'Visit Summary': 'विज़िट सारांश',
    'Visit Analysis': 'विज़िट विश्लेषण',
    'Customer Visits': 'ग्राहक विज़िट',
    'Customer': 'ग्राहक',
    'IHB Visits': 'IHB विज़िट',
    'IHB': 'IHB',
    'Influencer Visits': 'इन्फ्लुएंसर विज़िट',
    'Influencer': 'इन्फ्लुएंसर',
    'Prospects': 'संभावनाएं',
    'New Customer': 'नया ग्राहक',
    'Recent Customers': 'हाल के ग्राहक',
    'Top Influencers': 'शीर्ष इन्फ्लुएंसर',
    'No Data Available': 'डेटा उपलब्ध नहीं है',
    'Target': 'लक्ष्य',
    'Ach.': 'उपलब्धि',
  };

  // Bengali
  static const Map<String, String> bn = {
    'Dashboard': 'ড্যাশবোর্ড',
    'Menu': 'মেনু',
    'Team': 'দল',
    'Gift Distribution': 'উপহার বিতরণ',
    'Attendance': 'উপস্থিতি',
    'Expenses': 'খরচ',
    'Leave': 'ছুটি',
    'PJP': 'PJP',
    'Remote Orders': 'রিমোট অর্ডার',
    'Sync Locations': 'সিঙ্ক অবস্থান',
    'Meetings / Events': 'মিটিং / ইভেন্ট',
    'History': 'ইতিহাস',
    'Orders': 'অর্ডার',
    'Visits': 'ভিজিট',
    'Logout': 'লগ আউট',
    
    // Dashboard Specific
    'Welcome': 'স্বাগতম',
    'Sales Targets': 'বিক্রয়ের লক্ষ্য',
    'Target vs Achievement': 'লক্ষ্য বনাম অর্জন',
    'Performance': 'কর্মক্ষমতা',
    'Visit Count Analysis': 'ভিজিট গণনা বিশ্লেষণ',
    'Visit Summary': 'ভিজিট সারসংক্ষেপ',
    'Visit Analysis': 'ভিজিট বিশ্লেষণ',
    'Customer Visits': 'গ্রাহক ভিজিট',
    'Customer': 'গ্রাহক',
    'IHB Visits': 'IHB ভিজিট',
    'IHB': 'IHB',
    'Influencer Visits': 'ইনফ্লুয়েন্সার ভিজিট',
    'Influencer': 'ইনফ্লুয়েন্সার',
    'Prospects': 'সম্ভাবনা',
    'New Customer': 'নতুন গ্রাহক',
    'Recent Customers': 'সাম্প্রতিক গ্রাহক',
    'Top Influencers': 'শীর্ষ ইনফ্লুয়েন্সার',
    'No Data Available': 'কোন তথ্য নেই',
    'Target': 'লক্ষ্য',
    'Ach.': 'অর্জন',
  };

  static String tr(String key) {
    if (currentLanguage.value == 'Hindi') {
      return hi[key] ?? key;
    } else if (currentLanguage.value == 'Bengali') {
      return bn[key] ?? key;
    }
    return en[key] ?? key;
  }
}
