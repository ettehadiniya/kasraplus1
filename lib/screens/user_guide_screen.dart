import 'package:flutter/material.dart';

class UserGuideScreen extends StatelessWidget {
  const UserGuideScreen({super.key});

  static const List<Map<String, dynamic>> _sections = [
    {
      'title': '۱. فعال‌سازی بسته و بارگذاری فایل‌های آموزشی (.konkor)',
      'icon': Icons.vpn_key_rounded,
      'color': Color(0xFFF59E0B),
      'items': [
        'دریافت لایسنس: از منوی کشویی (بالا سمت راست) وارد بخش «فعال‌سازی بسته / کلید سخت‌افزاری» شوید، کد دستگاه خود را کپی کرده و برای پشتیبانی ارسال کنید تا کد فعال‌سازی اختصاصی شما صادر شود.',
        'وارد کردن محتوا: پس از باز شدن قفل بسته، روی دکمه + (بالا سمت چپ صفحه اصلی) بزنید و گزینه «بارگذاری فایل بسته آموزشی (.konkor)» را انتخاب کنید.',
        'حفظ پیشرفت: با هر بار وارد کردن فایل بسته جدید یا آپدیت‌شده، محتوای جدید بدون پاک شدن درصد پیشرفت و وضعیت لایتنر شما به برنامه اضافه می‌شود.',
      ],
    },
    {
      'title': '۲. داشبورد، پایه‌ها و نقشه استمرار',
      'icon': Icons.dashboard_rounded,
      'color': Color(0xFF10B981),
      'items': [
        'انتخاب پایه و درس: در صفحه داشبورد می‌توانید دروس را بر اساس پایه (دهم، یازدهم، دوازدهم، زبان، شبیه‌ساز کنکور و مشاوره) فیلتر کنید و وارد پودمان‌های هر کتاب شوید.',
        'نکته طلایی و یادآور روزانه: با هر بار باز شدن برنامه یک نکته کلیدی نمایش داده می‌شود و یادآور صبحگاهی/عصرگاهی تعداد مرورهای سررسیدشده امروز شما را نشان می‌دهد.',
        'نقشه استمرار مطالعه: جدول ۱۲ هفته اخیر فعالیت روزانه شما را ثبت می‌کند تا زنجیره مطالعه (Streak) خود را حفظ کنید.',
      ],
    },
    {
      'title': '۳. خلاصه دروس و خوانش صوتی هوشمند',
      'icon': Icons.auto_stories_rounded,
      'color': Color(0xFF38BDF8),
      'items': [
        'در تب «خلاصه دروس» (یا داخل هر پودمان) می‌توانید نکات کلیدی و خلاصه‌ها را مطالعه و تیک مطالعه بزنید.',
        'با دکمه «خوانش صوتی» می‌توانید متن خلاصه‌ها را با صدای طبیعی فارسی (با امکان انتخاب گوینده خانم دلارام یا آقا فرید) گوش دهید؛ این قابلیت برای مرور در مسیر یا هنگام استراحت عالی است.',
      ],
    },
    {
      'title': '۴. جعبه لایتنر هوشمند (تخصصی و لغات زبان)',
      'icon': Icons.style_rounded,
      'color': Color(0xFF6366F1),
      'items': [
        'فلش‌کارت‌های دروس تخصصی و لغات زبان به‌صورت جداگانه در ۵ خانه لایتنر دسته‌بندی شده‌اند و می‌توانید آن‌ها را بر اساس نام درس و پودمان فیلتر کنید.',
        'پاسخ درست هر کارت را به خانه بالاتر (با فاصله مرور طولانی‌تر) می‌برد و پاسخ اشتباه آن را برای تثبیت مجدد به خانه ۱ برمی‌گرداند.',
      ],
    },
    {
      'title': '۵. آزمون‌ساز، آزمون هوشمند و باکس اشتباهات',
      'icon': Icons.quiz_rounded,
      'color': Color(0xFFEC4899),
      'items': [
        'آزمون‌ساز: از تب پایین صفحه می‌توانید از هر درس و پودمان، آزمون تستی دلخواه (زمان‌دار یا آموزشی) بسازید.',
        'آزمون هوشمند: از داشبورد، به‌طور خودکار از سوالات غلط و پاسخ‌داده‌نشده شما یک آزمون زمان‌دار می‌سازد تا نقاط ضعفتان برطرف شود.',
        'باکس اشتباهات و دشوارها: تمام تست‌های غلط، نکات و کارت‌های دشوار شما در این بخش جمع می‌شوند تا قبل از آزمون آن‌ها را مرور کنید.',
        'کارنامه: در تب آخر می‌توانید درصد دقت، نمودار عملکرد و تحلیل پاسخنامه تشریحی خود را ببینید.',
      ],
    },
    {
      'title': '۶. برنامه هفتگی و جدول مرور ابینگهاوس',
      'icon': Icons.calendar_month_rounded,
      'color': Color(0xFF14B8A6),
      'items': [
        'برنامه هفتگی: اهداف مطالعه هر روز هفته را ثبت کنید تا درصد تکمیل برنامه شما به‌طور خودکار محاسبه شود.',
        'جدول مرور ابینگهاوس: نکات مهم را در بازه‌های علمی استاندارد یادآوری می‌کند تا مطالب از حافظه کوتاه‌مدت به بلندمدت منتقل شوند.',
      ],
    },
    {
      'title': '۷. جستجوی درسی',
      'icon': Icons.manage_search_rounded,
      'color': Color(0xFFF97316),
      'items': [
        'در تب «جستجوی درسی» کافی است یک کلمه یا اصطلاح را بنویسید تا برنامه به‌صورت هم‌زمان تمام تست‌ها، سوالات تشریحی، فلش‌کارت‌ها و خلاصه‌های مرتبط با آن را پیدا کند.',
      ],
    },
    {
      'title': '۸. لیگ هفتگی، روزشمار کنکور و به‌روزرسانی آنلاین',
      'icon': Icons.emoji_events_rounded,
      'color': Color(0xFFEAB308),
      'items': [
        'لیگ هفتگی: از منوی کشویی وارد لیگ شوید، نام مستعار خود را ثبت کنید و با زدن دکمه همگام‌سازی، امتیاز خود (حاصل استمرار، دقت آزمون و مرورها) را در جدول رتبه‌بندی زنده ببینید.',
        'روزشمار کنکور: تاریخ هدف کنکور خود را تنظیم کنید تا همیشه زمان باقی‌مانده را پیش چشم داشته باشید.',
        'دریافت مطالب و آپدیت برنامه: برای دریافت نکات مشاوره‌ای و پادکست‌های رایگان جدید روی دکمه + بالای صفحه بزنید؛ همچنین برای نصب نسخه‌های جدید نرم‌افزار، از منوی کشویی گزینه «بررسی نسخه جدید اپلیکیشن» را انتخاب کنید.',
      ],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'راهنمای استفاده از نرم‌افزار',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)],
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.amber.withOpacity(0.55)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: Colors.amber, size: 34),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'راهنمای جامع KASRA PLUS',
                            style: TextStyle(
                              color: Colors.amber,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'روی هر بخش بزنید تا توضیحات کاربردی آن باز شود.',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ..._sections.asMap().entries.map((entry) {
                final idx = entry.key;
                final sec = entry.value;
                final Color accent = sec['color'] as Color;
                final List<String> items = List<String>.from(sec['items'] as List);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: accent.withOpacity(isDark ? 0.42 : 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: idx == 0,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: accent.withOpacity(0.18),
                        child: Icon(sec['icon'] as IconData, color: accent, size: 20),
                      ),
                      title: Text(
                        sec['title'] as String,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          height: 1.4,
                        ),
                      ),
                      children: items
                          .map(
                            (line) => Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Icon(Icons.circle, size: 7, color: accent),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      line,
                                      style: const TextStyle(fontSize: 12.8, height: 1.75),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
