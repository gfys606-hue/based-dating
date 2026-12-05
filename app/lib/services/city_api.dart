import 'package:flutter/foundation.dart';

import 'api.dart';

/// Your city (supabase/migrations/20261006000029_cities.sql).
/// [current] updates everywhere it's shown (Home) as soon as you change it.
class CityApi {
  CityApi._();
  static final _db = Api.db;

  static List<Map<String, dynamic>> _rows(dynamic res) =>
      List<Map<String, dynamic>>.from((res as List).map((e) => Map<String, dynamic>.from(e as Map)));

  /// {slug, name, region} of the city you're in
  static final current = ValueNotifier<Map<String, dynamic>?>(null);

  static Future<Map<String, dynamic>?> mine() async {
    final r = await _db.rpc('my_city');
    final m = r == null ? null : Map<String, dynamic>.from(r as Map);
    current.value = m;
    return m;
  }

  /// Cities you can pick right now
  static Future<List<Map<String, dynamic>>> open() async => _rows(await _db.rpc('get_cities'));

  /// [lat]/[lng]: a fresh GPS fix, checked server-side against the city's coordinates
  /// (must be within 200 km) so people can't just claim a city they're not in.
  static Future<void> set(String slug, {double? lat, double? lng}) async {
    final r = await _db.rpc('set_city', params: {
      'p_city': slug,
      if (lat != null) 'p_lat': lat,
      if (lng != null) 'p_lng': lng,
    });
    current.value = r == null ? null : Map<String, dynamic>.from(r as Map);
  }

  /// Testing: find (or create, if nothing's within 200 km) the city for a GPS fix, with the
  /// place name OpenStreetMap gave for it (PlacesApi.reverseCity). Does not switch you to it --
  /// call [set] with the returned slug to actually move.
  static Future<Map<String, dynamic>> resolveOrCreate(double lat, double lng, String name, {String? region}) async {
    final r = await _db.rpc('resolve_or_create_city', params: {
      'p_lat': lat,
      'p_lng': lng,
      'p_name': name,
      if (region != null) 'p_region': region,
    });
    return Map<String, dynamic>.from(r as Map);
  }

  // ---------- admin ----------
  static Future<List<Map<String, dynamic>>> all() async => _rows(await _db.rpc('admin_cities'));
  static Future<void> add(String name, {String? region}) =>
      _db.rpc('admin_add_city', params: {'p_name': name, 'p_region': region});
  static Future<void> setOpen(String slug, bool open) =>
      _db.rpc('admin_set_city_active', params: {'p_city': slug, 'p_active': open});

  /// Member cap (null = no cap) and the local drinking age for bars and venue promos.
  static Future<void> setRules(String slug, int? cap, int drinkingAge) =>
      _db.rpc('admin_set_city_rules', params: {'p_city': slug, 'p_cap': cap, 'p_drinking_age': drinkingAge});
  /// Full cities with people waiting that are asking for your go-ahead to open some spots.
  static Future<List<Map<String, dynamic>>> pendingOpenings() async => _rows(await _db.rpc('admin_pending_openings'));

  /// Approve one: [n] spots open and the front of the line gets in (null = the suggested amount).
  static Future<int> approveOpening(int id, {int? n}) async =>
      (await _db.rpc('admin_approve_opening', params: {'p_id': id, if (n != null) 'p_n': n})) as int;
  static Future<void> declineOpening(int id) => _db.rpc('admin_decline_opening', params: {'p_id': id});

  /// Admin: give every member in a city [count] more invites (members first, then the waitlist).
  static Future<void> extraInvites(String slug, int count) =>
      _db.rpc('admin_city_invites', params: {'p_city': slug, 'p_count': count});
}
