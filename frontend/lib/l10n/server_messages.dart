import 'dart:ui' show Locale;

import 'strings.dart';

/// Pesan dari server selalu berbahasa Indonesia. Di sini pesan itu dikenali
/// lalu diterjemahkan ke bahasa yang sedang aktif. Pesan yang tidak dikenal
/// ditampilkan apa adanya.
class _Rule {
  final RegExp pattern;
  final String key;
  final List<String> args; // nama argumen sesuai urutan grup regex

  _Rule(String source, this.key, [this.args = const []])
      : pattern = RegExp('^$source\$', dotAll: true);
}

final List<_Rule> _errorRules = [
  _Rule(r'Format email tidak valid', 'sv_email_invalid'),
  _Rule(r'Email baru sama dengan yang lama', 'sv_email_same'),
  _Rule(r'Akun diblokir\. Hubungi admin\.', 'sv_account_blocked'),
  _Rule(r'Alasan blokir wajib diisi', 'sv_block_reason'),
  _Rule(r'Tidak bisa memblokir akun sendiri', 'sv_block_self'),
  _Rule(r'Akun admin tidak bisa diblokir', 'sv_block_admin'),
  _Rule(r'Akun sudah diblokir', 'sv_already_blocked'),
  _Rule(r'Akun tidak sedang diblokir', 'sv_not_blocked'),
  _Rule(r'Pengguna tidak ditemukan', 'sv_user_nf'),
  _Rule(r'blocked harus true/false', 'sv_blocked_bool'),
  _Rule(r'Jenis laporan tidak dikenal', 'sv_report_unknown'),
  _Rule(r'Akun tidak ditemukan', 'sv_account_nf'),
  _Rule(r'Token tidak ada', 'sv_token'),
  _Rule(r'Token tidak valid atau kedaluwarsa', 'sv_token'),
  _Rule(r'Hanya admin yang boleh mengakses', 'sv_admin_only'),
  _Rule(r'Endpoint tidak ditemukan', 'sv_ep_nf'),
  _Rule(r'Notifikasi tidak ditemukan', 'sv_notif_nf'),
  _Rule(r'Golongan darah / rhesus tidak valid', 'sv_blood_invalid'),
  _Rule(r'latitude dan longitude harus angka', 'sv_latlng'),
  _Rule(r'last_donation_date harus berformat YYYY-MM-DD', 'sv_last_date'),
  _Rule(r'Profil pendonor belum dibuat', 'sv_no_profile'),
  _Rule(r'is_available harus true/false', 'sv_available_bool'),
  _Rule(r"urgency harus 'critical', 'urgent', atau 'normal'",
      'sv_urgency_invalid'),
  _Rule(r'needed_by harus berupa tanggal dan jam yang valid',
      'sv_needed_invalid'),
  _Rule(r'Batas waktu harus di masa depan', 'sv_needed_past'),
  _Rule(r'Batas waktu maksimal (\d+) hari dari sekarang', 'sv_needed_max',
      ['n']),
  _Rule(r'patient_name dan hospital_name wajib diisi', 'sv_names_required'),
  _Rule(r'units_needed harus bilangan bulat 1-20', 'sv_units_invalid'),
  _Rule(r'Permintaan tidak ditemukan', 'sv_req_nf'),
  _Rule(r'Bukan permintaan milikmu', 'sv_not_owner'),
  _Rule(r'Permintaan tidak ditemukan atau tidak bisa dibatalkan',
      'sv_cancel_fail'),
  _Rule(r"response harus 'accepted' atau 'declined'", 'sv_response_invalid'),
  _Rule(r'Permintaan sudah tidak aktif', 'sv_req_inactive'),
  _Rule(r'Tidak ada undangan yang menunggu responsmu', 'sv_no_invite'),
  _Rule(r'donor_id wajib diisi', 'sv_donor_id'),
  _Rule(r'Pendonor ini belum menyanggupi', 'sv_not_committed'),
  _Rule(r'name, email, dan password wajib diisi', 'sv_reg_required'),
  _Rule(r'Password minimal 6 karakter', 'sv_pass_min'),
  _Rule(r'Email sudah terdaftar', 'sv_email_taken'),
  _Rule(r'email dan password wajib diisi', 'sv_login_required'),
  _Rule(r'Email atau password salah', 'sv_login_wrong'),
  _Rule(r'User tidak ditemukan', 'sv_user_nf'),
  _Rule(r'approve harus true/false', 'sv_approve_bool'),
  _Rule(r'Alasan penolakan wajib diisi', 'sv_reason_required'),
  _Rule(r'Permintaan tidak ditemukan atau sudah diverifikasi',
      'sv_verify_nf'),
  _Rule(r'eta_at harus berupa tanggal dan jam yang valid', 'sv_eta_invalid'),
  _Rule(r'Perkiraan waktu tiba harus di masa depan', 'sv_eta_past'),
  _Rule(r'Perkiraan waktu tiba maksimal (\d+) hari dari sekarang', 'sv_eta_max',
      ['n']),
  _Rule(r'Perkiraan waktu tiba tidak boleh melewati batas waktu permintaan',
      'sv_eta_after'),
  _Rule(r'eta_at wajib diisi', 'sv_eta_required'),
  _Rule(r'Kamu belum menyanggupi permintaan ini', 'sv_not_yours'),
  _Rule(r'leaderboard_anonymous harus true/false', 'sv_privacy_bool'),
  _Rule(r'Nama wajib diisi \(maksimal 100 karakter\)', 'sv_name_invalid'),
  _Rule(r'Nomor HP tidak valid', 'sv_phone_invalid'),
  _Rule(r'current_password dan new_password wajib diisi', 'sv_pw_fields'),
  _Rule(r'Password saat ini salah', 'sv_pw_wrong'),
  _Rule(r'Password baru harus berbeda dari yang lama', 'sv_pw_same'),
  _Rule(r'password wajib diisi', 'sv_pw_required'),
  _Rule(r'email, recovery_code, dan new_password wajib diisi', 'sv_reset_fields'),
  _Rule(r'Email atau kode pemulihan salah', 'sv_reset_wrong'),
  _Rule(r'Akun admin tidak bisa dihapus dari aplikasi', 'sv_admin_nodel'),
  _Rule(r'Terlalu banyak percobaan\. Coba lagi dalam (\d+) menit\.',
      'sv_too_many', ['n']),
  _Rule(r'max_distance_km harus bilangan bulat 1-200 atau null',
      'sv_dist_invalid'),
  _Rule(r'Judul acara wajib diisi \(3-150 karakter\)', 'sv_ev_title'),
  _Rule(r'starts_at dan ends_at harus berupa tanggal dan jam yang valid', 'sv_ev_dates'),
  _Rule(r'Waktu selesai harus setelah waktu mulai', 'sv_ev_end_before'),
  _Rule(r'Acara harus berakhir di masa depan', 'sv_ev_past'),
  _Rule(r'Acara maksimal (\d+) hari dari sekarang', 'sv_ev_far', ['n']),
  _Rule(r'quota harus bilangan bulat 1-10000 atau kosong', 'sv_ev_quota'),
  _Rule(r'Lokasi tidak ditemukan', 'sv_site_nf'),
  _Rule(r'Nama lokasi wajib diisi \(maksimal 150 karakter\)', 'sv_loc_name'),
  _Rule(r'latitude dan longitude di luar jangkauan', 'sv_coord_range'),
  _Rule(r'Acara tidak ditemukan', 'sv_ev_nf'),
  _Rule(r'Acara sudah dibatalkan', 'sv_ev_cancelled'),
  _Rule(r'Acara sudah selesai', 'sv_ev_over'),
  _Rule(r'Kuota acara sudah penuh', 'sv_ev_full'),
  _Rule(r'Kuota tidak boleh lebih kecil dari jumlah peserta saat ini',
      'sv_ev_quota_small'),
  _Rule(r'Alamat wajib diisi \(maksimal 255 karakter\)', 'sv_site_addr'),
  _Rule(r"kind harus 'pmi', 'hospital', atau 'other'", 'sv_site_kind'),
  _Rule(r'Terjadi kesalahan pada server', 'sv_server_error'),
  _Rule(r'Terjadi kesalahan \((\d+)\)\.', 'sv_http_error', ['code']),
  _Rule(r'Server tidak merespons\. Pastikan API sudah dijalankan\.',
      'net_timeout'),
  _Rule(r'Tidak bisa terhubung ke server\. Cek alamat API dan koneksimu\.',
      'net_offline'),
];

String _apply(_Rule rule, RegExpMatch m, AppStrings s) {
  final args = <String, Object>{};
  for (var i = 0; i < rule.args.length; i++) {
    args[rule.args[i]] = m.group(i + 1) ?? '';
  }
  return s.get(rule.key, args);
}

AppStrings _strings(String? code) =>
    AppStrings(Locale(code ?? AppStrings.activeCode));

/// Menerjemahkan pesan galat dari server atau jaringan.
String translateServerError(String raw, {String? languageCode}) {
  final s = _strings(languageCode);
  for (final rule in _errorRules) {
    final m = rule.pattern.firstMatch(raw);
    if (m != null) return _apply(rule, m, s);
  }
  return raw;
}

/// Judul dan isi notifikasi setelah diterjemahkan.
class NotificationText {
  final String title;
  final String message;

  const NotificationText(this.title, this.message);
}

final _needTitle =
    RegExp(r'^(\[KRITIS\] |\[SEGERA\] )?Dibutuhkan darah (\S+)$');
final _needMsg = RegExp(
    r'^(.+) membutuhkan (\d+) kantong darah (\S+)\. Jarak sekitar ([\d.]+) km dari lokasimu\.$',
    dotAll: true);
final _widenMsg =
    RegExp(r'^Pencarian diperluas ke radius (\d+) km \((\d+) pendonor baru diundang\)\.$');
final _commitMsg = RegExp(
    r'^(.+) bersedia mendonorkan darah untuk (.+) \(([\d.]+) km\)\.$',
    dotAll: true);
final _approvedMsg =
    RegExp(r'^Permintaanmu aktif dan (\d+) pendonor terdekat sudah diundang\.$');
final _rejectedMsg = RegExp(r'^Alasan: (.+)$', dotAll: true);
final _etaMsg = RegExp(
    r'^(.+) memperbarui perkiraan waktu tiba untuk (.+)\.$',
    dotAll: true);
final _evNewTitle = RegExp(r'^Acara donor baru: (.+)$', dotAll: true);
final _evNewMsg = RegExp(
    r'^(.+) di (.+) pada (.+)\. Jarak sekitar ([\d.]+) km dari lokasimu\.$',
    dotAll: true);
final _evUpdMsg =
    RegExp(r'^(.+) diperbarui\. Cek waktu dan lokasi terbaru\.$', dotAll: true);
final _evCanMsg =
    RegExp(r'^(.+) dibatalkan oleh penyelenggara\.$', dotAll: true);
final _withdrawMsg = RegExp(
    r'^(.+) tidak jadi mendonorkan darah untuk (.+)\.$',
    dotAll: true);

/// Menerjemahkan notifikasi dari server. Yang tidak dikenal dibiarkan apa adanya.
NotificationText translateNotification(String title, String message,
    {String? languageCode}) {
  final s = _strings(languageCode);
  final isEn = (languageCode ?? AppStrings.activeCode) == 'en';

  final nt = _needTitle.firstMatch(title);
  final nm = _needMsg.firstMatch(message);
  if (nt != null && nm != null) {
    final prefix = nt.group(1) == null
        ? ''
        : (isEn
            ? (nt.group(1)!.contains('KRITIS') ? '[CRITICAL] ' : '[URGENT] ')
            : nt.group(1)!);
    return NotificationText(
      prefix + s.get('nf_need_title', {'blood': nt.group(2)!}),
      s.get('nf_need_msg', {
        'hospital': nm.group(1)!,
        'units': nm.group(2)!,
        'blood': nm.group(3)!,
        'km': nm.group(4)!,
      }),
    );
  }

  final et = _evNewTitle.firstMatch(title);
  final em = _evNewMsg.firstMatch(message);
  if (et != null && em != null) {
    return NotificationText(
      s.get('nf_ev_new_title', {'title': et.group(1)!}),
      s.get('nf_ev_new_msg', {
        'title': em.group(1)!,
        'place': em.group(2)!,
        'when': em.group(3)!,
        'km': em.group(4)!,
      }),
    );
  }

  switch (title) {
    case 'Acara donor diperbarui':
      final m = _evUpdMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(s.get('nf_ev_upd_title'),
            s.get('nf_ev_upd_msg', {'title': m.group(1)!}));
      }
    case 'Acara donor dibatalkan':
      final m = _evCanMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(s.get('nf_ev_can_title'),
            s.get('nf_ev_can_msg', {'title': m.group(1)!}));
      }
    case 'Permintaan kedaluwarsa':
      final key = message.startsWith('Batas waktu')
          ? 'nf_expired_deadline'
          : 'nf_expired_radius';
      return NotificationText(s.get('nf_expired_title'), s.get(key));
    case 'Pencarian diperluas':
      final m = _widenMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(s.get('nf_widen_title'),
            s.get('nf_widen_msg', {'km': m.group(1)!, 'n': m.group(2)!}));
      }
    case 'Ada pendonor yang menyanggupi':
      final m = _commitMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(
            s.get('nf_commit_title'),
            s.get('nf_commit_msg', {
              'donor': m.group(1)!,
              'patient': m.group(2)!,
              'km': m.group(3)!,
            }));
      }
    case 'Terima kasih sudah mendonor':
      return NotificationText(
          s.get('nf_thanks_title'), s.get('nf_thanks_msg'));
    case 'Permintaan disetujui':
      final m = _approvedMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(
            s.get('nf_approved_title'), s.get('nf_approved_msg', {'n': m.group(1)!}));
      }
    case 'Jadwal pendonor diperbarui':
      final m = _etaMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(
            s.get('nf_eta_title'),
            s.get('nf_eta_msg',
                {'donor': m.group(1)!, 'patient': m.group(2)!}));
      }
    case 'Pendonor membatalkan':
      final m = _withdrawMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(
            s.get('nf_withdraw_title'),
            s.get('nf_withdraw_msg',
                {'donor': m.group(1)!, 'patient': m.group(2)!}));
      }
    case 'Permintaan ditolak':
      final m = _rejectedMsg.firstMatch(message);
      if (m != null) {
        return NotificationText(s.get('nf_rejected_title'),
            s.get('nf_rejected_msg', {'reason': m.group(1)!}));
      }
  }
  return NotificationText(title, message);
}
