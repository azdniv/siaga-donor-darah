import 'package:flutter_test/flutter_test.dart';
import '../lib/models/eligibility.dart';

void main() {
  final now = DateTime(2026, 11, 29);

  EligibilityResult run(EligibilityInput i) =>
      evaluateEligibility(i, intervalDays: 90, now: now);

  test('dewasa sehat tanpa keluhan dinyatakan layak', () {
    final r = run(const EligibilityInput(age: 25, weightKg: 60));
    expect(r.status, EligibilityStatus.eligible);
    expect(r.issues, isEmpty);
  });

  test('berat di bawah 45 kg ditunda; 45-54 kg hanya catatan', () {
    expect(run(const EligibilityInput(age: 25, weightKg: 44)).status,
        EligibilityStatus.postponed);
    final r = run(const EligibilityInput(age: 25, weightKg: 50));
    expect(r.status, EligibilityStatus.eligible);
    expect(r.notes, hasLength(1));
  });

  test('jeda donor 90 hari dihitung dengan sisa hari', () {
    final r = run(EligibilityInput(
        age: 25, weightKg: 60, lastDonation: DateTime(2026, 10, 1)));
    expect(r.status, EligibilityStatus.postponed);
    expect(r.issues.single.args['n'], 31);
    final ok = run(EligibilityInput(
        age: 25, weightKg: 60, lastDonation: DateTime(2026, 8, 31)));
    expect(ok.status, EligibilityStatus.eligible);
  });

  test('batas usia berbeda untuk donor pertama dan ulang', () {
    expect(run(const EligibilityInput(age: 16, weightKg: 60)).status,
        EligibilityStatus.postponed);
    expect(run(const EligibilityInput(age: 62, weightKg: 60)).status,
        EligibilityStatus.consult);
    expect(
        run(const EligibilityInput(
                age: 62, weightKg: 60, donatedBefore: true))
            .status,
        EligibilityStatus.eligible);
    expect(
        run(const EligibilityInput(
                age: 66, weightKg: 60, donatedBefore: true))
            .status,
        EligibilityStatus.consult);
  });

  test('prioritas status: tidak boleh > ditunda > konsultasi', () {
    expect(
        run(const EligibilityInput(
                age: 25, weightKg: 60, onMedication: true, feverOrFlu: true))
            .status,
        EligibilityStatus.postponed);
    expect(
        run(const EligibilityInput(
                age: 25,
                weightKg: 60,
                feverOrFlu: true,
                seriousCondition: true))
            .status,
        EligibilityStatus.notAllowed);
    expect(
        run(const EligibilityInput(
                age: 25, weightKg: 60, onMedication: true))
            .status,
        EligibilityStatus.consult);
  });
}
