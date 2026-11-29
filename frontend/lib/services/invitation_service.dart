import '../models/donor_profile.dart';
import '../models/invitation.dart';
import 'api_client.dart';

/// Panggilan API untuk sisi pendonor: undangan, jawaban, dan riwayat.
class InvitationService {
  final ApiClient _api;

  InvitationService(this._api);

  Future<List<Invitation>> invitations() async {
    final data = await _api.get('/donors/me/invitations') as List<dynamic>;
    return data
        .map((e) => Invitation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DonationRecord>> history() async {
    final data = await _api.get('/donors/me/history') as List<dynamic>;
    return data
        .map((e) => DonationRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Menyanggupi (true) atau menolak (false) sebuah undangan.
  Future<void> respond(int requestId,
      {required bool accept, DateTime? eta}) async {
    await _api.post('/requests/$requestId/respond', {
      'response': accept ? 'accepted' : 'declined',
      if (accept && eta != null) 'eta_at': eta.toUtc().toIso8601String(),
    });
  }

  /// Memperbarui perkiraan waktu tiba.
  Future<void> updateEta(int requestId, DateTime eta) async {
    await _api.patch(
        '/requests/$requestId/eta', {'eta_at': eta.toUtc().toIso8601String()});
  }

  /// Membatalkan kesanggupan.
  Future<void> withdraw(int requestId) async {
    await _api.patch('/requests/$requestId/withdraw');
  }

  /// Profil pendonor; null bila belum dibuat.
  Future<DonorProfile?> profile() async {
    try {
      final data = await _api.get('/donors/me');
      return DonorProfile.fromJson(data as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }
}
