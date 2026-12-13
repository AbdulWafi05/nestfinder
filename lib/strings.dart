import 'package:flutter/widgets.dart';

import 'settings.dart';

/// English and Malay text for the app screens. Add a line here to add a string:
///   'key': ('English', 'Bahasa Melayu'),
const Map<String, (String, String)> kText = {
  // ---- navigation ----
  'nav_home': ('Home', 'Utama'),
  'nav_saved': ('Saved', 'Disimpan'),
  'nav_alerts': ('Alerts', 'Makluman'),
  'nav_profile': ('Profile', 'Profil'),
  'nav_dashboard': ('Dashboard', 'Papan pemuka'),
  'nav_listings': ('Listings', 'Senarai'),
  'nav_requests': ('Requests', 'Permintaan'),
  'nav_admin': ('Admin', 'Admin'),

  // ---- home ----
  'hero_title': (
    'Your Property Hub\nfor All Needs',
    'Pusat Hartanah Anda\nUntuk Semua Keperluan',
  ),
  'search_here': ('Search here', 'Cari di sini'),
  'categories': ('Categories', 'Kategori'),
  'recently_added': ('Recently Added', 'Baru Ditambah'),
  'properties_n': ('{n} properties', '{n} hartanah'),
  'per_month': ('/ mo', '/ bln'),
  'no_listings': ('No properties yet', 'Belum ada hartanah'),
  'alerts_empty': ('No notifications yet', 'Belum ada makluman'),
  'landlord_hero': (
    'Landlord Dashboard\nWelcome, {name}',
    'Papan Pemuka Tuan Tanah\nSelamat datang, {name}',
  ),
  'overview': ('Overview', 'Gambaran keseluruhan'),
  'quick_actions': ('Quick actions', 'Tindakan pantas'),
  'listings': ('Listings', 'Senarai'),
  'requests': ('Requests', 'Permintaan'),
  'enquiries': ('Enquiries', 'Pertanyaan'),
  'add_listing': ('Add a new listing', 'Tambah senarai baharu'),
  'handle_requests': (
    'Handle viewing and booking requests',
    'Urus permintaan tontonan dan tempahan',
  ),
  'see_enquiries': ('See tenant enquiries', 'Lihat pertanyaan penyewa'),
  'coming_soon': ('Coming soon', 'Akan datang'),
  'admin_hero': ('Admin Console', 'Konsol Admin'),
  'coming_next': ('Coming next', 'Seterusnya'),
  'admin_review': (
    'Review landlord applications',
    'Semak permohonan tuan tanah',
  ),
  'admin_remove': ('Remove fake listings', 'Buang senarai palsu'),
  'admin_users': ('Manage all users', 'Urus semua pengguna'),
  'landlord_empty_listings': (
    'Your listings will appear here',
    'Senarai anda akan dipaparkan di sini',
  ),
  'landlord_empty_requests': (
    'Viewing and booking requests will appear here',
    'Permintaan tontonan dan tempahan akan dipaparkan di sini',
  ),

  // ---- common ----
  'cancel': ('Cancel', 'Batal'),
  'save': ('Save changes', 'Simpan perubahan'),
  'retry': ('Try again', 'Cuba lagi'),
  'apply': ('Apply', 'Guna'),
  'reset': ('Reset', 'Set semula'),
  'required': ('This field is required', 'Ruangan ini diperlukan'),
  'load_failed': (
    'Could not load. Please try again.',
    'Tidak dapat memuatkan. Sila cuba lagi.',
  ),
  'filters': ('Filters', 'Penapis'),
  'search': ('Search', 'Cari'),
  'nothing_match': (
    'Nothing matches your search',
    'Tiada yang sepadan dengan carian anda',
  ),

  // ---- profile hub ----
  'profile': ('Profile', 'Profil'),
  'role_account': ('{role} account', 'Akaun {role}'),
  'sec_account': ('Account', 'Akaun'),
  'sec_activity': ('My activity', 'Aktiviti saya'),
  'sec_more': ('More', 'Lain-lain'),
  'edit_profile': ('Edit profile', 'Sunting profil'),
  'edit_profile_sub': ('Name, phone and address', 'Nama, telefon dan alamat'),
  'change_password': ('Change password', 'Tukar kata laluan'),
  'favourites': ('Favourites', 'Kegemaran'),
  'favourites_sub': ('Places you saved', 'Tempat yang anda simpan'),
  'history': ('Transaction history', 'Sejarah transaksi'),
  'history_sub': (
    'Past bookings and book again',
    'Tempahan lepas dan tempah semula',
  ),
  'settings': ('General settings', 'Tetapan am'),
  'settings_sub': ('Language and theme', 'Bahasa dan tema'),
  'faq': ('FAQ', 'Soalan lazim'),
  'faq_sub': ('Answers to common questions', 'Jawapan kepada soalan lazim'),
  'delete_account': ('Delete account', 'Padam akaun'),
  'logout': ('Log out', 'Log keluar'),
  // ---- new profile layout ----
  'my_account': ('My account', 'Akaun saya'),
  'tab_buying': ('Buying', 'Membeli'),
  'tab_selling': ('Selling', 'Menjual'),
  'view_profile': ('View profile', 'Lihat profil'),
  'my_purchases': ('Transaction record', 'Rekod transaksi'),
  'my_likes': ('My likes', 'Kegemaran saya'),
  'my_listings': ('My listings', 'Senarai saya'),
  'n_listings': ('{n} listings', '{n} senarai'),
  'my_sales': ('My sales and progress', 'Jualan dan kemajuan saya'),
  'insights': ('Insights', 'Analitik'),
  'settings_title': ('Settings', 'Tetapan'),
  'sales_to_start': ('To start', 'Untuk dimulakan'),
  'sales_in_progress': ('In progress', 'Dalam proses'),
  'sales_completed': ('Completed', 'Selesai'),
  'sales_cancelled': ('Cancelled', 'Dibatalkan'),
  // ---- settings hub / edit profile / addresses ----
  'login_security': ('Login and security', 'Log masuk dan keselamatan'),
  'data_privacy': ('Data & Privacy Settings', 'Tetapan data & privasi'),
  'st_prefs': ('Your preferences', 'Pilihan anda'),
  'my_addresses': ('My Addresses', 'Alamat saya'),
  'dark_mode': ('Dark Mode', 'Mod gelap'),
  'deact_del_title': (
    'Deactivate or delete account',
    'Nyahaktif atau padam akaun',
  ),
  'deact_title': ('Deactivate Account', 'Nyahaktifkan akaun'),
  'deact_body': (
    'Disable your account temporarily and reactivate it any time you want by logging in again.',
    'Lumpuhkan akaun anda buat sementara dan aktifkan semula bila-bila masa dengan log masuk semula.',
  ),
  'del_body2': (
    "Delete your account permanently. You'll have to create a new account to use the app in the future.",
    'Padam akaun anda secara kekal. Anda perlu mencipta akaun baharu untuk menggunakan aplikasi ini.',
  ),
  'continue_btn': ('Continue', 'Teruskan'),
  'deact_confirm_title': (
    'Deactivate your account?',
    'Nyahaktifkan akaun anda?',
  ),
  'deact_confirm_body': (
    'You will be logged out. Log in again whenever you want to reactivate it.',
    'Anda akan dilog keluar. Log masuk semula bila-bila masa untuk mengaktifkannya.',
  ),
  'deact_btn': ('Deactivate', 'Nyahaktif'),
  'deactivated': (
    'Your account has been deactivated',
    'Akaun anda telah dinyahaktifkan',
  ),
  'ep_account': ('Account details', 'Butiran akaun'),
  'ep_account_note': (
    'This info appears on your public profile',
    'Maklumat ini dipaparkan pada profil awam anda',
  ),
  'ep_business': ('Business details', 'Butiran perniagaan'),
  'ep_business_note': (
    'Shown to customers who view your listings',
    'Dipaparkan kepada pelanggan yang melihat senarai anda',
  ),
  'ep_private': ('Private details', 'Butiran peribadi'),
  'ep_private_note': ('Only you can see this', 'Hanya anda boleh melihat ini'),
  'username': ('Username', 'Nama pengguna'),
  'username_locked': (
    'Username cannot be changed',
    'Nama pengguna tidak boleh ditukar',
  ),
  'display_name': ('Display name (Optional)', 'Nama paparan (Pilihan)'),
  'marketplace': ('Marketplace', 'Pasaran'),
  'region_opt': ('Region (Optional)', 'Negeri (Pilihan)'),
  'city_opt': ('City (Optional)', 'Bandar (Pilihan)'),
  'campus_field': ('My campus', 'Kampus saya'),
  'campus_hint': (
    'The map and distances in Search are centred on this campus.',
    'Peta dan jarak dalam Carian dipusatkan pada kampus ini.',
  ),
  'bio': ('Bio (Optional)', 'Bio (Pilihan)'),
  'bio_hint': (
    'Describe your bio (optional)',
    'Ceritakan tentang anda (pilihan)',
  ),
  'company_name': ('Company name (Optional)', 'Nama syarikat (Pilihan)'),
  'reg_no': (
    'Business registration number (Optional)',
    'No. pendaftaran perniagaan (Pilihan)',
  ),
  'contact_no': (
    'Contact number (Optional)',
    'Nombor untuk dihubungi (Pilihan)',
  ),
  'biz_email': ('Business email (Optional)', 'E-mel perniagaan (Pilihan)'),
  'website': ('Your website (Optional)', 'Laman web anda (Pilihan)'),
  'biz_address': ('Business address', 'Alamat perniagaan'),
  'op_hours': ('Operating hours', 'Waktu operasi'),
  'choose': ('Choose', 'Pilih'),
  'hours_open': ('Opening time', 'Waktu buka'),
  'hours_close': ('Closing time', 'Waktu tutup'),
  'identity_no': ('Identity / Passport number', 'No. kad pengenalan / pasport'),
  'home_address': ('Home address', 'Alamat rumah'),
  'mobile_no': ('Mobile number', 'Nombor telefon bimbit'),
  'gender': ('Gender (Optional)', 'Jantina (Pilihan)'),
  'g_male': ('Male', 'Lelaki'),
  'g_female': ('Female', 'Perempuan'),
  'g_none': ('Prefer not to say', 'Tidak mahu nyatakan'),
  'birthday': ('Birthday (Optional)', 'Tarikh lahir (Pilihan)'),
  'invalid_email': ('Enter a valid email', 'Masukkan e-mel yang sah'),
  'done': ('Done', 'Selesai'),
  'addr_title': ('My Addresses', 'Alamat saya'),
  'addr_empty': ('No saved addresses yet', 'Belum ada alamat disimpan'),
  'addr_add': ('Add new address', 'Tambah alamat baharu'),
  'addr_edit': ('Edit address', 'Sunting alamat'),
  'addr_label': ('Label', 'Label'),
  'addr_home': ('Home', 'Rumah'),
  'addr_work': ('Work', 'Tempat kerja'),
  'addr_other': ('Other', 'Lain-lain'),
  'addr_recipient': ('Recipient name', 'Nama penerima'),
  'addr_line': ('Street address', 'Alamat jalan'),
  'region': ('State', 'Negeri'),
  'addr_postcode': ('Postcode', 'Poskod'),
  'addr_postcode_bad': ('Enter a 5-digit postcode', 'Masukkan poskod 5 digit'),
  'addr_default': ('Default', 'Lalai'),
  'addr_set_default': ('Set as default', 'Jadikan lalai'),
  'addr_make_default': (
    'Use as my default address',
    'Guna sebagai alamat lalai saya',
  ),
  'addr_delete_q': ('Delete this address?', 'Padam alamat ini?'),
  'addr_saved': ('Address saved', 'Alamat disimpan'),
  'addr_deleted': ('Address deleted', 'Alamat dipadam'),
  'sales_sub': (
    'Payments to approve or cancel',
    'Pembayaran untuk diluluskan atau dibatalkan',
  ),
  'sales_empty': ('No sales yet', 'Belum ada jualan'),
  'approve_payment': ('Approve payment', 'Luluskan bayaran'),
  'cancel_payment': ('Cancel payment', 'Batalkan bayaran'),
  'nav_users': ('Users', 'Pengguna'),
  'nav_applications': ('Landlords', 'Tuan rumah'),
  'sales_returns': ('Returns', 'Pemulangan'),
  'no_active_order': ('No active order', 'Tiada pesanan aktif'),
  'no_active_order_sub': (
    'Any active order will be shown here',
    'Pesanan aktif akan dipaparkan di sini',
  ),
  'account_stats': ('Account stats', 'Statistik akaun'),
  'last_7_days': (
    'Last 7 days ({from} - {to})',
    '7 hari lepas ({from} - {to})',
  ),
  'total_clicks': ('Total listing clicks', 'Jumlah klik senarai'),
  'profile_visits': ('Profile visits', 'Lawatan profil'),
  'total_sales': ('Total sales', 'Jumlah jualan'),
  'sales_note': (
    'Only payments that went through. Cancelled bookings are not counted.',
    'Hanya bayaran yang berjaya. Tempahan dibatalkan tidak dikira.',
  ),
  'sales_by_type': ('Sales by property type', 'Jualan mengikut jenis hartanah'),
  'no_sales_yet': ('No paid bookings yet', 'Belum ada tempahan dibayar'),
  'insights_load_fail': (
    'Could not load the click and visit numbers',
    'Tidak dapat memuatkan bilangan klik dan lawatan',
  ),
  'view_landlord_profile': ('View landlord profile', 'Lihat profil tuan rumah'),
  'landlord_profile': ('Landlord profile', 'Profil tuan rumah'),
  'about': ('About', 'Tentang'),
  'contact_details': ('Contact', 'Hubungi'),
  'no_profile_details': (
    'This landlord has not added profile details yet.',
    'Tuan rumah ini belum menambah butiran profil.',
  ),
  'acct_type_title': ('Create account as', 'Daftar akaun sebagai'),
  'acct_customer': ('Customer', 'Pelanggan'),
  'acct_customer_sub': ('Find and rent a place', 'Cari dan sewa tempat'),
  'acct_landlord': ('Landlord', 'Tuan rumah'),
  'acct_landlord_sub': (
    'List properties. Needs a quick approval by our team',
    'Senaraikan hartanah. Perlu kelulusan pasukan kami',
  ),
  'remove': ('Remove', 'Buang'),

  // ---- edit profile ----
  'full_name': ('Full name', 'Nama penuh'),
  'phone': ('Phone number', 'Nombor telefon'),
  'address': ('Address', 'Alamat'),
  'email': ('Email', 'E-mel'),
  'email_locked': (
    'Your email cannot be changed here',
    'E-mel anda tidak boleh ditukar di sini',
  ),
  'profile_saved': ('Profile updated', 'Profil dikemas kini'),
  'invalid_phone': (
    'Enter a valid phone number',
    'Masukkan nombor telefon yang sah',
  ),
  'name_short': (
    'Enter your name (at least 2 characters)',
    'Masukkan nama anda (sekurang-kurangnya 2 aksara)',
  ),

  // ---- change password ----
  'current_password': ('Current password', 'Kata laluan semasa'),
  'new_password': ('New password', 'Kata laluan baharu'),
  'confirm_password': ('Confirm new password', 'Sahkan kata laluan baharu'),
  'pw_must_have': ('Password must have :', 'Kata laluan mesti mempunyai :'),
  'pw_len': ('At least 8 characters', 'Sekurang-kurangnya 8 aksara'),
  'pw_case': ('Upper and lowercase letters', 'Huruf besar dan huruf kecil'),
  'pw_num': ('At least one number', 'Sekurang-kurangnya satu nombor'),
  'pw_mismatch': ('Passwords do not match', 'Kata laluan tidak sepadan'),
  'pw_changed': ('Password updated', 'Kata laluan dikemas kini'),
  'pw_wrong_current': (
    'Your current password is incorrect',
    'Kata laluan semasa anda tidak betul',
  ),
  'pw_social_note': (
    'You signed in with Google, so you can set a password for this app without entering a current one.',
    'Anda log masuk dengan Google, jadi anda boleh menetapkan kata laluan untuk aplikasi ini tanpa kata laluan semasa.',
  ),
  'pw_enter_current': (
    'Enter your current password',
    'Masukkan kata laluan semasa anda',
  ),

  // ---- delete account ----
  'delete_title': ('Delete your account?', 'Padam akaun anda?'),
  'delete_body': (
    'This permanently deletes your account, profile and favourites. Past transactions are kept as records that are no longer linked to you. This cannot be undone.',
    'Ini akan memadam akaun, profil dan kegemaran anda secara kekal. Transaksi lepas disimpan sebagai rekod yang tidak lagi dipautkan kepada anda. Ini tidak boleh dibatalkan.',
  ),
  'delete_type': ('Type DELETE to confirm', 'Taip DELETE untuk mengesahkan'),
  'delete_btn': ('Delete', 'Padam'),
  'deleted': ('Your account has been deleted', 'Akaun anda telah dipadam'),

  // ---- settings ----
  'language': ('Language', 'Bahasa'),
  'lang_en': ('English', 'English'),
  'lang_ms': ('Bahasa Melayu', 'Bahasa Melayu'),
  'theme': ('Theme', 'Tema'),
  'theme_light': ('Light', 'Cerah'),
  'theme_dark': ('Dark', 'Gelap'),
  'settings_note': ('Saved on this device.', 'Disimpan pada peranti ini.'),

  // ---- FAQ ----
  'faq_search': ('Search questions', 'Cari soalan'),
  'faq_none': ('No matching questions', 'Tiada soalan yang sepadan'),
  'faq_q1': (
    'How do I save a property to my favourites?',
    'Bagaimana saya menyimpan hartanah ke kegemaran?',
  ),
  'faq_a1': (
    'Tap the heart on any property on the Home screen. Find everything you saved under Profile > Favourites, where you can search and filter.',
    'Ketik ikon hati pada mana-mana hartanah di skrin Utama. Semua yang anda simpan ada di Profil > Kegemaran, di mana anda boleh mencari dan menapis.',
  ),
  'faq_q2': (
    'How do I book a place again?',
    'Bagaimana saya menempah semula sesuatu tempat?',
  ),
  'faq_a2': (
    'Open Profile > Transaction history and tap Book again on a past transaction. Pick a new start date and we check availability first. If the dates are taken, we suggest the next free date.',
    'Buka Profil > Sejarah transaksi dan ketik Tempah semula pada transaksi lepas. Pilih tarikh mula baharu dan kami semak ketersediaan dahulu. Jika tarikh telah diambil, kami cadangkan tarikh kosong seterusnya.',
  ),
  'faq_q3': (
    'What does the status Pending mean?',
    'Apakah maksud status Menunggu?',
  ),
  'faq_a3': (
    'Your booking is recorded and is waiting for confirmation. Dates held by a pending booking are not offered to other people.',
    'Tempahan anda telah direkodkan dan menunggu pengesahan. Tarikh yang dipegang oleh tempahan menunggu tidak ditawarkan kepada orang lain.',
  ),
  'faq_q4': (
    'How do I change or reset my password?',
    'Bagaimana saya menukar atau menetapkan semula kata laluan?',
  ),
  'faq_a4': (
    'Go to Profile > Change password. If you forgot it, log out and tap Forgot Password on the login screen. We email you a code.',
    'Pergi ke Profil > Tukar kata laluan. Jika anda terlupa, log keluar dan ketik Forgot Password di skrin log masuk. Kami akan e-melkan kod kepada anda.',
  ),
  'faq_q5': (
    'How do I become a landlord?',
    'Bagaimana saya menjadi tuan tanah?',
  ),
  'faq_a5': (
    'On the login or register screen, tap "Are you part of the property? Apply as landlord", then submit your business details and documents. We email you once your request has been reviewed.',
    'Di skrin log masuk atau daftar, ketik "Are you part of the property? Apply as landlord", kemudian hantar butiran perniagaan dan dokumen anda. Kami akan e-mel anda selepas permintaan disemak.',
  ),
  'faq_q6': (
    'How do I change the language or theme?',
    'Bagaimana saya menukar bahasa atau tema?',
  ),
  'faq_a6': (
    'Open Profile > General settings and choose English or Bahasa Melayu, and Light or Dark.',
    'Buka Profil > Tetapan am dan pilih English atau Bahasa Melayu, serta Cerah atau Gelap.',
  ),
  'faq_q7': (
    'How do I delete my account?',
    'Bagaimana saya memadam akaun saya?',
  ),
  'faq_a7': (
    'Open Profile > Delete account and confirm. This is permanent, so please be sure first.',
    'Buka Profil > Padam akaun dan sahkan. Ini adalah kekal, jadi pastikan dahulu.',
  ),

  // ---- favourites ----
  'fav_title': ('Favourites', 'Kegemaran'),
  'fav_search': ('Search saved places', 'Cari tempat yang disimpan'),
  'fav_empty': (
    'No favourites yet.\nTap the heart on a property to save it.',
    'Belum ada kegemaran.\nKetik ikon hati pada hartanah untuk menyimpannya.',
  ),
  'adv_search': ('Advanced search', 'Carian lanjutan'),
  'city': ('City', 'Bandar'),
  'all_cities': ('All cities', 'Semua bandar'),
  'prop_type': ('Property type', 'Jenis hartanah'),
  'price_range': ('Price per month (RM)', 'Harga sebulan (RM)'),
  'bedrooms_min': ('Bedrooms (minimum)', 'Bilik tidur (minimum)'),
  'any': ('Any', 'Mana-mana'),
  'available_only': ('Available only', 'Yang tersedia sahaja'),
  'sort_by': ('Sort by', 'Isih mengikut'),
  'sort_recent': ('Recently saved', 'Baru disimpan'),
  'sort_low': ('Price: low to high', 'Harga: rendah ke tinggi'),
  'sort_high': ('Price: high to low', 'Harga: tinggi ke rendah'),
  'sort_name': ('Name A to Z', 'Nama A hingga Z'),
  'removed_fav': ('Removed from favourites', 'Dibuang daripada kegemaran'),
  'unavailable': ('Unavailable', 'Tidak tersedia'),
  'beds_n': ('{n} bed', '{n} bilik'),
  'baths_n': ('{n} bath', '{n} bilik air'),

  // ---- transaction history ----
  'hist_title': ('Transaction record', 'Rekod transaksi'),
  'hist_search': (
    'Search property, city or reference',
    'Cari hartanah, bandar atau rujukan',
  ),
  'hist_empty': ('No transactions yet', 'Belum ada transaksi'),
  'period': ('Period', 'Tempoh'),
  'p_all': ('All time', 'Sepanjang masa'),
  'p_7': ('Last 7 days', '7 hari lepas'),
  'p_14': ('Last 14 days', '14 hari lepas'),
  'p_30': ('Last 30 days', '30 hari lepas'),
  'p_90': ('Last 90 days', '90 hari lepas'),
  'p_custom': ('Custom range', 'Julat tersuai'),
  'status': ('Status', 'Status'),
  's_all': ('All', 'Semua'),
  's_paid': ('Paid', 'Dibayar'),
  's_pending': ('Pending', 'Menunggu'),
  's_cancelled': ('Cancelled', 'Dibatalkan'),
  'amount_range': ('Amount (RM)', 'Jumlah (RM)'),
  'sort_newest': ('Newest first', 'Terbaharu dahulu'),
  'sort_oldest': ('Oldest first', 'Terlama dahulu'),
  'sort_amount_high': ('Amount: high to low', 'Jumlah: tinggi ke rendah'),
  'sort_amount_low': ('Amount: low to high', 'Jumlah: rendah ke tinggi'),
  'ref': ('Ref', 'Rujukan'),
  'months_n': ('{n} month(s)', '{n} bulan'),
  'starts': ('Starts', 'Bermula'),
  'book_again': ('Book again', 'Tempah semula'),

  // ---- book again sheet ----
  'rebook_title': ('Book again', 'Tempah semula'),
  'rebook_duration': (
    'Duration (same as before)',
    'Tempoh (sama seperti sebelum ini)',
  ),
  'rebook_price': ('Current price', 'Harga semasa'),
  'rebook_total': ('Total', 'Jumlah'),
  'rebook_start': ('New start date', 'Tarikh mula baharu'),
  'rebook_check': ('Check availability', 'Semak ketersediaan'),
  'rebook_free': ('Available for these dates', 'Tersedia untuk tarikh ini'),
  'rebook_taken': (
    'Not available from this date.',
    'Tidak tersedia dari tarikh ini.',
  ),
  'rebook_next': (
    'Next available start: {date}',
    'Tarikh mula kosong seterusnya: {date}',
  ),
  'rebook_none': (
    'No free dates in the next year.',
    'Tiada tarikh kosong dalam setahun akan datang.',
  ),
  'rebook_use': ('Use this date', 'Guna tarikh ini'),
  'rebook_confirm': ('Confirm booking', 'Sahkan tempahan'),
  'rebook_done': (
    'Booking created. It is now Pending.',
    'Tempahan dibuat. Statusnya kini Menunggu.',
  ),
  'rebook_gone': (
    'This property is no longer listed, so it cannot be booked again.',
    'Hartanah ini tidak lagi disenaraikan, jadi tidak boleh ditempah semula.',
  ),
  // ---- search tab ----
  'nav_search': ('Search', 'Cari'),
  'clear': ('Clear', 'Kosongkan'),
  'recent_searches': ('Recent searches', 'Carian terkini'),
  'explore_areas': ('Explore areas', 'Terokai kawasan'),
  'filters_applied': ('{n} filters applied', '{n} penapis digunakan'),
  'clear_filters': ('Clear filters', 'Kosongkan penapis'),
  'apply_n': ('Apply · {n} found', 'Guna · {n} dijumpai'),
  'wait_listings': (
    'Listings are still loading, please wait a moment',
    'Senarai masih dimuatkan, sila tunggu sebentar',
  ),
  'show_all': ('Show all', 'Tunjuk semua'),
  'remove_fav': ('Remove from favourites', 'Buang daripada kegemaran'),
  'view_all_n': ('View all {n} properties', 'Lihat semua {n} hartanah'),
  'back': ('Back', 'Kembali'),
  'results_for': ('Results for “{q}”', 'Keputusan untuk “{q}”'),
  'all_props': ('All properties', 'Semua hartanah'),
  'n_found': ('{n} properties found', '{n} hartanah dijumpai'),
  'view_list': ('List', 'Senarai'),
  'view_map': ('Maps', 'Peta'),
  'no_match_hint': (
    'Try another keyword or clear some filters.',
    'Cuba kata kunci lain atau kosongkan beberapa penapis.',
  ),
  'brand': ('NestFinder', 'NestFinder'),
  // ---- two-step verification, confirmations (added) ----
  'mfa_title': ('Two-step verification', 'Pengesahan dua langkah'),
  'mfa_sub': ('Add a code step after your password so only you can log in.', 'Tambah langkah kod selepas kata laluan supaya hanya anda boleh log masuk.'),
  'mfa_off': ('Off', 'Mati'),
  'mfa_on': ('On', 'Hidup'),
  'mfa_email_title': ('Email code', 'Kod e-mel'),
  'mfa_email_desc': ('We email a 6-digit code each time you log in.', 'Kami e-melkan kod 6 digit setiap kali anda log masuk.'),
  'mfa_phone_title': ('Phone code (SMS)', 'Kod telefon (SMS)'),
  'mfa_phone_desc': ('We text a 6-digit code to your verified number.', 'Kami hantar kod 6 digit ke nombor anda yang telah disahkan.'),
  'mfa_turn_off_first': ('Turn off the other method first to switch.', 'Matikan kaedah lain dahulu untuk bertukar.'),
  'mfa_enable': ('Turn on', 'Hidupkan'),
  'mfa_disable': ('Turn off', 'Matikan'),
  'mfa_disable_title': ('Turn off two-step verification?', 'Matikan pengesahan dua langkah?'),
  'mfa_disable_body': ('Your account will only be protected by your password. We will send a code first to confirm it is you.', 'Akaun anda hanya dilindungi kata laluan. Kami akan hantar kod dahulu untuk mengesahkan ini anda.'),
  'mfa_send_code': ('Send code', 'Hantar kod'),
  'mfa_enter_code': ('Enter the 6-digit code', 'Masukkan kod 6 digit'),
  'mfa_sent_to': ('We sent a code to {dest}', 'Kami telah hantar kod ke {dest}'),
  'mfa_verify': ('Verify', 'Sahkan'),
  'mfa_resend': ('Resend code', 'Hantar semula kod'),
  'mfa_resend_in': ('Resend in {s}s', 'Hantar semula dalam {s}s'),
  'mfa_new_code': ('A new code has been sent', 'Kod baharu telah dihantar'),
  'mfa_too_many': ('Too many wrong codes. Try again in {s} seconds.', 'Terlalu banyak kod salah. Cuba lagi dalam {s} saat.'),
  'mfa_6digits': ('Enter all 6 digits', 'Masukkan kesemua 6 digit'),
  'mfa_enabled_email': ('Email codes are now on. You will need a code each time you log in.', 'Kod e-mel kini dihidupkan. Anda memerlukan kod setiap kali log masuk.'),
  'mfa_enabled_phone': ('Phone codes are now on and your number is verified.', 'Kod telefon kini dihidupkan dan nombor anda telah disahkan.'),
  'mfa_disabled_msg': ('Two-step verification is now off.', 'Pengesahan dua langkah kini dimatikan.'),
  'mfa_success': ('All set', 'Selesai'),
  'mfa_phone_number': ('Mobile number', 'Nombor telefon bimbit'),
  'mfa_phone_hint': ('e.g. 012-345 6789', 'cth. 012-345 6789'),
  'mfa_phone_help': ('We will text a code to this number to prove it is yours. Message rates from your carrier may apply.', 'Kami akan hantar kod ke nombor ini untuk membuktikan ia milik anda. Caj mesej pengendali anda mungkin dikenakan.'),
  'mfa_phone_confirm_title': ('Send a code to this number?', 'Hantar kod ke nombor ini?'),
  'mfa_email_confirm_title': ('Turn on email codes?', 'Hidupkan kod e-mel?'),
  'mfa_email_confirm_body': ('We will send a code to {dest} to confirm you can read it.', 'Kami akan hantar kod ke {dest} untuk mengesahkan anda boleh membacanya.'),
  'mfa_use_other': ('Use a different account', 'Guna akaun lain'),
  'mfa_login_title': ('Enter your code', 'Masukkan kod anda'),
  'mfa_login_sub': ('One more step to protect your account.', 'Satu lagi langkah untuk melindungi akaun anda.'),
  'mfa_not_ready': ('Phone codes need an SMS provider in Supabase. See supabase/mfa_setup.sql.', 'Kod telefon memerlukan penyedia SMS dalam Supabase. Lihat supabase/mfa_setup.sql.'),
  'phone_verified': ('Verified', 'Disahkan'),
  'phone_not_verified': ('Not verified', 'Belum disahkan'),
  'phone_verify': ('Verify', 'Sahkan'),
  'phone_changed_note': ('Sign-in codes still go to {dest} until you verify the new number.', 'Kod log masuk masih dihantar ke {dest} sehingga anda sahkan nombor baharu.'),
  'phone_invalid': ('Enter a valid phone number', 'Masukkan nombor telefon yang sah'),
  'cfm_save_profile': ('Save your profile?', 'Simpan profil anda?'),
  'cfm_save_profile_body': ('Your changes will be saved to your account.', 'Perubahan anda akan disimpan ke akaun anda.'),
  'cfm_save': ('Save', 'Simpan'),
  'cfm_logout': ('Log out?', 'Log keluar?'),
  'cfm_logout_body': ('You will need to log in again to use NestFinder.', 'Anda perlu log masuk semula untuk menggunakan NestFinder.'),
  'cfm_logout_btn': ('Log out', 'Log keluar'),
  'cfm_change_pw': ('Change your password?', 'Tukar kata laluan anda?'),
  'cfm_change_pw_body': ('Other devices will keep working until their session ends. Use the new password from now on.', 'Peranti lain akan terus berfungsi sehingga sesi tamat. Gunakan kata laluan baharu mulai sekarang.'),
  'cfm_save_address': ('Save this address?', 'Simpan alamat ini?'),
  'cfm_rebook': ('Book this property again?', 'Tempah semula hartanah ini?'),
  'cfm_rebook_btn': ('Book', 'Tempah'),
  'cfm_hide': ('Hide this listing?', 'Sembunyikan penyenaraian ini?'),
  'cfm_hide_body': ('Customers will not see it in search until you show it again.', 'Pelanggan tidak akan melihatnya dalam carian sehingga anda tunjukkannya semula.'),
  'cfm_hide_btn': ('Hide', 'Sembunyi'),
  'pw_same_as_old': ('New password must be different from the current one','Kata laluan baharu mesti berbeza daripada yang semasa'),
  'phone_switch_note': ('Verifying a phone number turns on phone codes and replaces email codes for login.','Mengesahkan nombor telefon akan menghidupkan kod telefon dan menggantikan kod e-mel untuk log masuk.'),
  'fix_errors': ('Please fix the highlighted fields.', 'Sila betulkan ruangan yang ditandakan.'),
};

extension Tr on BuildContext {
  /// Current language ('en' or 'ms'). Using it makes the widget rebuild on change.
  String get lang =>
      dependOnInheritedWidgetOfExactType<AppScope>()?.notifier?.lang ??
      settings.lang;

  String tr(String key) {
    final v = kText[key];
    if (v == null) return key;
    return lang == 'ms' ? v.$2 : v.$1;
  }

  String trn(String key, Map<String, String> values) {
    var s = tr(key);
    values.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  String date(DateTime d) => fmtDate(lang, d);
}

const _enMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _msMonths = [
  'Jan',
  'Feb',
  'Mac',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Ogo',
  'Sep',
  'Okt',
  'Nov',
  'Dis',
];

String fmtDate(String lang, DateTime d) {
  final m = (lang == 'ms' ? _msMonths : _enMonths)[d.month - 1];
  return '${d.day.toString().padLeft(2, '0')} $m ${d.year}';
}

/// 1800 -> "RM 1,800", 1234.5 -> "RM 1,234.50"
String money(num v) {
  final whole = v == v.roundToDouble();
  final parts = v.toStringAsFixed(whole ? 0 : 2).split('.');
  final grouped = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'RM ${parts.length > 1 ? '$grouped.${parts[1]}' : grouped}';
}
