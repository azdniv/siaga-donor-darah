/// Hasil pemeriksaan kelayakan donor mandiri. Hanya perkiraan awal:
/// keputusan akhir selalu ada pada petugas atau dokter di tempat donor.
enum EligibilityStatus { eligible, consult, postponed, notAllowed }

/// Jawaban pengguna pada formulir cek kelayakan.
class EligibilityInput {
  final int? age;
  final double? weightKg;

  /// Pernah donor sebelumnya (menentukan batas usia atas).
  final bool donatedBefore;

  /// Tanggal donor terakhir; null bila belum pernah atau tidak diketahui.
  final DateTime? lastDonation;
  final bool feverOrFlu;
  final bool pregnantOrNursing;

  /// Riwayat HIV, hepatitis B/C, kanker, penyakit jantung berat, atau
  /// diabetes dengan insulin.
  final bool seriousCondition;
  final bool onMedication;

  const EligibilityInput({
    this.age,
    this.weightKg,
    this.donatedBefore = false,
    this.lastDonation,
    this.feverOrFlu = false,
    this.pregnantOrNursing = false,
    this.seriousCondition = false,
    this.onMedication = false,
  });
}

/// Satu temuan: kunci teks terjemahan, argumennya, dan tingkatnya.
class EligibilityIssue {
  final String key;
  final Map<String, Object> args;
  final EligibilityStatus level;

  const EligibilityIssue(this.key, this.level, [this.args = const {}]);
}

class EligibilityResult {
  final EligibilityStatus status;
  final List<EligibilityIssue> issues;

  /// Catatan tambahan yang tidak mengubah status (mis. batas kantong 350 mL).
  final List<EligibilityIssue> notes;

  const EligibilityResult(this.status, this.issues, this.notes);
}

EligibilityResult evaluateEligibility(
  EligibilityInput input, {
  required int intervalDays,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  final issues = <EligibilityIssue>[];
  final notes = <EligibilityIssue>[];

  final age = input.age;
  if (age != null) {
    if (age < 17) {
      issues.add(const EligibilityIssue(
          'el_age_young', EligibilityStatus.postponed));
    } else if (!input.donatedBefore && age > 60) {
      issues.add(const EligibilityIssue(
          'el_age_old_first', EligibilityStatus.consult));
    } else if (input.donatedBefore && age > 65) {
      issues.add(const EligibilityIssue(
          'el_age_old_repeat', EligibilityStatus.consult));
    }
  }

  final w = input.weightKg;
  if (w != null) {
    if (w < 45) {
      issues.add(const EligibilityIssue(
          'el_weight_low', EligibilityStatus.postponed));
    } else if (w < 55) {
      notes.add(const EligibilityIssue(
          'el_weight_note', EligibilityStatus.eligible));
    }
  }

  final last = input.lastDonation;
  if (last != null) {
    final lastDay = DateTime(last.year, last.month, last.day);
    final nextOk = lastDay.add(Duration(days: intervalDays));
    if (today.isBefore(nextOk)) {
      issues.add(EligibilityIssue(
        'el_interval',
        EligibilityStatus.postponed,
        {'n': nextOk.difference(today).inDays, 'days': intervalDays},
      ));
    }
  }

  if (input.feverOrFlu) {
    issues.add(const EligibilityIssue(
        'el_sick', EligibilityStatus.postponed));
  }
  if (input.pregnantOrNursing) {
    issues.add(const EligibilityIssue(
        'el_pregnant', EligibilityStatus.postponed));
  }
  if (input.seriousCondition) {
    issues.add(const EligibilityIssue(
        'el_serious', EligibilityStatus.notAllowed));
  }
  if (input.onMedication) {
    issues.add(const EligibilityIssue(
        'el_medication', EligibilityStatus.consult));
  }

  EligibilityStatus status = EligibilityStatus.eligible;
  for (final level in const [
    EligibilityStatus.notAllowed,
    EligibilityStatus.postponed,
    EligibilityStatus.consult,
  ]) {
    if (issues.any((i) => i.level == level)) {
      status = level;
      break;
    }
  }
  return EligibilityResult(status, issues, notes);
}
