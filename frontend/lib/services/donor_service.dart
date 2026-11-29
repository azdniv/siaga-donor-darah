import '../models/donor_stats.dart';
import 'api_client.dart';

/// Panggilan API untuk pencapaian donor: statistik, papan peringkat, privasi.
class DonorService {
  final ApiClient _api;

  DonorService(this._api);

  Future<DonorStats> stats() async => DonorStats.fromJson(
      (await _api.get('/donors/me/stats')) as Map<String, dynamic>);

  Future<Leaderboard> leaderboard() async => Leaderboard.fromJson(
      (await _api.get('/donors/leaderboard')) as Map<String, dynamic>);

  Future<void> setAnonymous(bool value) async {
    await _api.patch('/donors/me/privacy', {'leaderboard_anonymous': value});
  }
}
