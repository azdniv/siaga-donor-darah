import '../models/donor_event.dart';
import 'api_client.dart';

/// Panggilan API untuk acara donor dan lokasi donor.
class EventService {
  final ApiClient _api;

  EventService(this._api);

  List<DonorEvent> _events(dynamic data) => (data as List<dynamic>)
      .map((e) => DonorEvent.fromJson(e as Map<String, dynamic>))
      .toList();

  DonorEvent _event(dynamic data) =>
      DonorEvent.fromJson(data as Map<String, dynamic>);

  Future<List<DonorEvent>> upcoming() async => _events(await _api.get('/events'));

  Future<List<DonorEvent>> past() async =>
      _events(await _api.get('/events?past=1'));

  Future<List<DonorEvent>> mine() async =>
      _events(await _api.get('/events/mine'));

  Future<DonorEvent> get(int id) async => _event(await _api.get('/events/$id'));

  Future<DonorEvent> join(int id) async =>
      _event(await _api.post('/events/$id/rsvp'));

  Future<DonorEvent> leave(int id) async =>
      _event(await _api.delete('/events/$id/rsvp'));

  // --- Admin ---

  Future<DonorEvent> create(Map<String, dynamic> body) async =>
      _event(await _api.post('/events', body));

  Future<DonorEvent> update(int id, Map<String, dynamic> body) async =>
      _event(await _api.put('/events/$id', body));

  Future<DonorEvent> cancel(int id) async =>
      _event(await _api.post('/events/$id/cancel'));

  // --- Lokasi ---

  Future<List<DonationSite>> sites() async {
    final data = await _api.get('/sites') as List<dynamic>;
    return data
        .map((e) => DonationSite.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DonationSite> createSite(Map<String, dynamic> body) async =>
      DonationSite.fromJson(
          await _api.post('/sites', body) as Map<String, dynamic>);

  Future<DonationSite> updateSite(int id, Map<String, dynamic> body) async =>
      DonationSite.fromJson(
          await _api.put('/sites/$id', body) as Map<String, dynamic>);

  Future<void> deleteSite(int id) async {
    await _api.delete('/sites/$id');
  }
}
