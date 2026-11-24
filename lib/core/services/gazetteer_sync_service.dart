import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/geocoding_result.dart';

/// Licensing & attribution entry for a data source in the Benue gazetteer
/// (returned by `GET /api/v1/places/gazetteer/attribution` or embedded in the
/// snapshot's `sources` array).
class GazetteerAttributionSource {
  const GazetteerAttributionSource({
    required this.name,
    required this.license,
    required this.url,
    required this.attribution,
    this.count,
    this.note,
  });

  factory GazetteerAttributionSource.fromJson(Map<String, dynamic> json) {
    return GazetteerAttributionSource(
      name: (json['name'] ?? json['id'] ?? '').toString().trim(),
      license: (json['license'] ?? '').toString().trim(),
      url: (json['url'] ?? '').toString().trim(),
      attribution:
          (json['attribution'] ?? json['description'] ?? '').toString().trim(),
      count: (json['count'] as num?)?.toInt(),
      note: json['note']?.toString().trim(),
    );
  }

  final String name;
  final String license;
  final String url;
  final String attribution;
  final int? count;
  final String? note;
}

/// Response from `GET /api/v1/places/gazetteer/search`.
class GazetteerRemoteSearchResponse {
  const GazetteerRemoteSearchResponse({
    required this.results,
    required this.bestScore,
    required this.strongMatch,
  });

  final List<GeocodingResult> results;
  final int bestScore;
  final bool strongMatch;
}

class _VersionCheckOutcome {
  const _VersionCheckOutcome._({
    this.payload,
    this.notModified = false,
    this.unavailable = false,
  });

  const _VersionCheckOutcome.payload(Map<String, dynamic> data)
      : this._(payload: data);
  const _VersionCheckOutcome.notModified() : this._(notModified: true);
  const _VersionCheckOutcome.unavailable() : this._(unavailable: true);

  final Map<String, dynamic>? payload;
  final bool notModified;
  final bool unavailable;
}

/// Keeps the on-device Benue gazetteer in sync with the backend snapshot and
/// exposes the companion `/search`, `/reverse`, and `/attribution` endpoints.
///
/// The bundled JSON remains the offline seed, but it is no longer the source
/// of truth: on cold launch (and on a 6-hour interval) the app asks the backend
/// for its current version and downloads the full gzipped snapshot only when it
/// is newer than the local cache. New addresses therefore go live without an
/// app-store release.
///
/// Backend contract (public, no auth, mounted under `/api/v1/places/gazetteer`):
///
/// ```
/// GET, HEAD /api/v1/places/gazetteer/version
/// 200 { "version": "2026-10-23T15:30:00Z",
///       "generated_at": "2026-10-05T12:12:33Z",
///       "entry_count": 2025,
///       "checksum_sha256": "8064c57c...",
///       "snapshot_url": "/api/v1/places/gazetteer" }
/// ETag / If-None-Match -> 304 Not Modified
///
/// GET, HEAD /api/v1/places/gazetteer
/// 200 { "schema_version": 1, "version": "...", "generated_at": "...",
///       "state": "Benue", "towns": [...], "entry_count": 2025,
///       "sources": [...], "entries": [...] }
/// Content-Encoding: gzip, ETag / If-None-Match -> 304 Not Modified
///
/// GET /api/v1/places/gazetteer/search?q=...&lat=...&lng=...&limit=6
/// GET /api/v1/places/gazetteer/reverse?lat=...&lng=...
/// GET /api/v1/places/gazetteer/attribution
/// ```
class GazetteerSyncService {
  GazetteerSyncService._();

  static final GazetteerSyncService instance = GazetteerSyncService._();

  static const String _cacheFileName = 'benue_gazetteer.cache.json';
  static const String _assetPath = 'assets/data/benue_gazetteer.json';
  static const String _prefsEtag = 'vr_gazetteer_etag';
  static const String _prefsVersionEtag = 'vr_gazetteer_version_etag';
  static const String _prefsVersion = 'vr_gazetteer_version';
  static const String _prefsChecksum = 'vr_gazetteer_checksum';
  static const String _prefsLastCheck = 'vr_gazetteer_last_check';

  /// Avoid hitting the backend more than once every 6 hours.
  static const Duration _checkInterval = Duration(hours: 6);
  static const Duration _timeout = Duration(seconds: 15);

  static http.Client _client = http.Client();
  static File? _testCacheFile;

  /// Replaces the HTTP client in unit tests.
  @visibleForTesting
  static void setTestClient(http.Client client) {
    _client = client;
  }

  /// Overrides the on-disk cache file location in unit tests so tests do not
  /// require platform channels for `path_provider`.
  @visibleForTesting
  static void setTestCacheFile(File? file) {
    _testCacheFile = file;
  }

  /// Resets in-flight state and test overrides.
  @visibleForTesting
  static void resetForTesting() {
    instance._inFlight = null;
    _testCacheFile = null;
    _client = http.Client();
  }

  Future<Map<String, dynamic>?>? _inFlight;

  /// Reads the last downloaded snapshot. Returns null when no valid cache
  /// exists (first install, corruption, unsupported platform).
  Future<Map<String, dynamic>?> readCache() async {
    try {
      final file = await _cacheFile();
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final decoded = _unwrapMap(jsonDecode(raw));
      if (decoded != null &&
          decoded['entries'] is List &&
          (decoded['entries'] as List).isNotEmpty) {
        return decoded;
      }
    } catch (error) {
      if (kDebugMode) debugPrint('[GazetteerSync] cache read failed: $error');
    }
    return null;
  }

  /// Checks `/api/v1/places/gazetteer/version` (at most every 6 hours, or
  /// immediately when [force] is true) and downloads the full snapshot from
  /// `/api/v1/places/gazetteer` only when a newer version is available.
  ///
  /// Returns the fresh document (ready to parse) or null when the local data
  /// is already current or the backend is unavailable. Never throws and only
  /// runs one sync at a time.
  Future<Map<String, dynamic>?> syncIfStale({
    String? knownVersion,
    bool force = false,
  }) {
    final running = _inFlight;
    if (running != null) return running;

    final future = _sync(knownVersion: knownVersion, force: force);
    _inFlight = future;
    return future.whenComplete(() {
      _inFlight = null;
    });
  }

  Future<Map<String, dynamic>?> _sync({
    String? knownVersion,
    bool force = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      if (!force) {
        final lastCheck = DateTime.tryParse(
          prefs.getString(_prefsLastCheck) ?? '',
        );
        if (lastCheck != null &&
            now.difference(lastCheck).abs() < _checkInterval) {
          return null;
        }
      }

      final persistedVersion = prefs.getString(_prefsVersion)?.trim() ?? '';
      final localVersion = _pickNewerVersion(
        knownVersion?.trim() ?? '',
        persistedVersion,
      );
      final localChecksum = prefs.getString(_prefsChecksum)?.trim() ?? '';

      final versionOutcome = await _fetchVersion(
        prefs,
        hasLocalVersion: localVersion.isNotEmpty,
      );

      if (versionOutcome.notModified) {
        await prefs.setString(_prefsLastCheck, now.toIso8601String());
        if (localVersion.isNotEmpty && persistedVersion.isEmpty) {
          await prefs.setString(_prefsVersion, localVersion);
        }
        return null;
      }

      final versionPayload = versionOutcome.payload;
      if (versionPayload != null) {
        await prefs.setString(_prefsLastCheck, now.toIso8601String());
        final remoteVersion = versionOf(versionPayload);
        final remoteChecksum = _checksumOf(versionPayload);

        final versionChanged =
            remoteVersion.isEmpty ||
            localVersion.isEmpty ||
            isRemoteNewer(remoteVersion, localVersion);
        final checksumChanged =
            remoteChecksum.isNotEmpty &&
            localChecksum.isNotEmpty &&
            remoteChecksum != localChecksum;

        if (!versionChanged && !checksumChanged) {
          if (localVersion.isNotEmpty && persistedVersion != localVersion) {
            await prefs.setString(_prefsVersion, localVersion);
          }
          if (remoteChecksum.isNotEmpty && localChecksum.isEmpty) {
            await prefs.setString(_prefsChecksum, remoteChecksum);
          }
          return null;
        }

        return await _download(
          prefs,
          expectedVersion: remoteVersion,
          expectedChecksum: remoteChecksum,
        );
      }

      // Version endpoint unavailable (offline or not reachable). Fall back to
      // a conditional download, still rate-limited by the check timestamp.
      final downloaded = await _download(prefs);
      await prefs.setString(_prefsLastCheck, now.toIso8601String());
      return downloaded;
    } catch (error) {
      if (kDebugMode) debugPrint('[GazetteerSync] sync failed: $error');
      return null;
    }
  }

  Future<_VersionCheckOutcome> _fetchVersion(
    SharedPreferences prefs, {
    required bool hasLocalVersion,
  }) async {
    try {
      final etag = prefs.getString(_prefsVersionEtag);
      final response = await _client
          .get(
            Uri.parse(ApiConfig.placesGazetteerVersion),
            headers: {
              'Accept': 'application/json',
              if (hasLocalVersion && etag != null && etag.isNotEmpty)
                'If-None-Match': etag,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 304) {
        return const _VersionCheckOutcome.notModified();
      }
      if (response.statusCode != 200) {
        return const _VersionCheckOutcome.unavailable();
      }

      final newEtag = _headerOf(response.headers, 'etag');
      if (newEtag != null && newEtag.isNotEmpty) {
        await prefs.setString(_prefsVersionEtag, newEtag);
      }

      final decoded = _unwrapMap(jsonDecode(_decodeBody(response)));
      if (decoded == null) {
        return const _VersionCheckOutcome.unavailable();
      }
      return _VersionCheckOutcome.payload(decoded);
    } catch (_) {
      return const _VersionCheckOutcome.unavailable();
    }
  }

  Future<Map<String, dynamic>?> _download(
    SharedPreferences prefs, {
    String? expectedVersion,
    String? expectedChecksum,
  }) async {
    try {
      final etag = prefs.getString(_prefsEtag);
      final response = await _client
          .get(
            Uri.parse(ApiConfig.placesGazetteer),
            headers: {
              'Accept': 'application/json',
              'Accept-Encoding': 'gzip',
              if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 304) return null;
      if (response.statusCode != 200) return null;

      final bodyText = _decodeBody(response);
      final decoded = _unwrapMap(jsonDecode(bodyText));
      if (decoded == null ||
          decoded['entries'] is! List ||
          (decoded['entries'] as List).isEmpty) {
        return null;
      }

      final newEtag = _headerOf(response.headers, 'etag');
      if (newEtag != null && newEtag.isNotEmpty) {
        await prefs.setString(_prefsEtag, newEtag);
      }

      final version = versionOf(decoded).isNotEmpty
          ? versionOf(decoded)
          : (expectedVersion ?? '');
      if (version.isNotEmpty) {
        await prefs.setString(_prefsVersion, version);
      }

      final checksum = _checksumOf(decoded).isNotEmpty
          ? _checksumOf(decoded)
          : (expectedChecksum ?? '');
      if (checksum.isNotEmpty) {
        await prefs.setString(_prefsChecksum, checksum);
      }

      await _writeCache(bodyText);
      if (kDebugMode) {
        debugPrint(
          '[GazetteerSync] downloaded ${(decoded['entries'] as List).length} '
          'entries (version $version)',
        );
      }
      return decoded;
    } catch (error) {
      if (kDebugMode) debugPrint('[GazetteerSync] download failed: $error');
      return null;
    }
  }

  /// Queries `GET /api/v1/places/gazetteer/search?q=...&lat=...&lng=...&limit=6`.
  ///
  /// Primarily used by web/admin clients or as a fallback when the local
  /// snapshot has not been loaded yet.
  Future<GazetteerRemoteSearchResponse?> searchRemote(
    String query, {
    LatLng? proximity,
    int limit = 6,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return null;

    try {
      final params = <String, String>{
        'q': trimmed,
        'limit': limit.clamp(1, 20).toString(),
        if (proximity != null) ...{
          'lat': proximity.latitude.toString(),
          'lng': proximity.longitude.toString(),
        },
      };
      final uri = Uri.parse(
        ApiConfig.placesGazetteerSearch,
      ).replace(queryParameters: params);

      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
      if (response.statusCode != 200) return null;

      final decoded = _unwrapMap(jsonDecode(_decodeBody(response)));
      if (decoded == null) return null;

      final rawResults = decoded['results'];
      final results = <GeocodingResult>[];
      if (rawResults is List) {
        for (final item in rawResults.whereType<Map<String, dynamic>>()) {
          final lat = (item['lat'] as num?)?.toDouble();
          final lng = (item['lng'] as num?)?.toDouble();
          if (lat == null || lng == null) continue;
          final shortName =
              (item['shortName'] ?? item['name'] ?? '').toString().trim();
          final locality = (item['locality'] ?? '').toString().trim();
          final placeName = (item['placeName'] ?? '').toString().trim().isNotEmpty
              ? (item['placeName'] as String).trim()
              : (locality.isEmpty
                    ? '$shortName, Benue, Nigeria'
                    : '$shortName, $locality, Benue, Nigeria');
          if (shortName.isEmpty && placeName.isEmpty) continue;
          results.add(
            GeocodingResult(
              placeName: placeName,
              shortName: shortName.isNotEmpty ? shortName : placeName,
              location: LatLng(lat, lng),
            ),
          );
        }
      }

      final meta = decoded['meta'] is Map<String, dynamic>
          ? decoded['meta'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final bestScore = (meta['bestScore'] as num?)?.toInt() ??
          (results.isEmpty ? 99 : 0);
      final strongMatch = meta['strongMatch'] as bool? ?? (bestScore <= 1);

      return GazetteerRemoteSearchResponse(
        results: results,
        bestScore: bestScore,
        strongMatch: strongMatch,
      );
    } catch (error) {
      if (kDebugMode) debugPrint('[GazetteerSync] searchRemote failed: $error');
      return null;
    }
  }

  /// Queries `GET /api/v1/places/gazetteer/reverse?lat=...&lng=...`.
  ///
  /// Returns `null` when the coordinate is outside the 1,000 m gazetteer radius
  /// (`{ "match": null }`) or if the endpoint is unreachable.
  Future<GeocodingResult?> reverseRemote(LatLng point) async {
    try {
      final uri = Uri.parse(ApiConfig.placesGazetteerReverse).replace(
        queryParameters: {
          'lat': point.latitude.toString(),
          'lng': point.longitude.toString(),
        },
      );
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
      if (response.statusCode != 200) return null;

      final decoded = _unwrapMap(jsonDecode(_decodeBody(response)));
      if (decoded == null) return null;

      final match = decoded['match'];
      final placeName = (decoded['placeName'] ?? '').toString().trim();
      if (match == null || placeName.isEmpty) return null;

      final shortName = (decoded['shortName'] ?? '').toString().trim();
      var location = point;
      final loc = decoded['location'];
      if (loc is Map<String, dynamic>) {
        final lat = (loc['lat'] as num?)?.toDouble();
        final lng = (loc['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          location = LatLng(lat, lng);
        }
      }

      return GeocodingResult(
        placeName: placeName,
        shortName: shortName.isNotEmpty ? shortName : placeName,
        location: location,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[GazetteerSync] reverseRemote failed: $error');
      }
      return null;
    }
  }

  /// Queries `GET /api/v1/places/gazetteer/attribution` for data source
  /// licenses & attribution (GeoNames, Wikidata, Overture Places, Curated).
  ///
  /// Falls back to the cached or bundled gazetteer's `sources` array when
  /// offline.
  Future<List<GazetteerAttributionSource>> fetchAttribution() async {
    try {
      final response = await _client
          .get(
            Uri.parse(ApiConfig.placesGazetteerAttribution),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final bodyText = _decodeBody(response);
        final dynamic rawJson = jsonDecode(bodyText);
        final parsed = _parseAttributionPayload(rawJson);
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[GazetteerSync] fetchAttribution remote failed: $error');
      }
    }

    // Offline fallback: read from cached snapshot or bundled asset.
    final cached = await readCache();
    if (cached != null) {
      final fromCache = _parseAttributionPayload(cached);
      if (fromCache.isNotEmpty) return fromCache;
    }

    try {
      final raw = await rootBundle.loadString(_assetPath);
      final bundled = jsonDecode(raw);
      final fromAsset = _parseAttributionPayload(bundled);
      if (fromAsset.isNotEmpty) return fromAsset;
    } catch (_) {}

    return const [];
  }

  static List<GazetteerAttributionSource> _parseAttributionPayload(
    dynamic raw,
  ) {
    if (raw is List) {
      return raw
          .whereType<Map<String, dynamic>>()
          .map(GazetteerAttributionSource.fromJson)
          .where((s) => s.name.isNotEmpty || s.attribution.isNotEmpty)
          .toList();
    }
    if (raw is Map<String, dynamic>) {
      final unwrapped = _unwrapMap(raw) ?? raw;
      final sources = unwrapped['sources'] ?? unwrapped['attributions'];
      if (sources is List) {
        return sources
            .whereType<Map<String, dynamic>>()
            .map(GazetteerAttributionSource.fromJson)
            .where((s) => s.name.isNotEmpty || s.attribution.isNotEmpty)
            .toList();
      }
    }
    return const [];
  }

  Future<void> _writeCache(String raw) async {
    try {
      final file = await _cacheFile();
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(raw, flush: true);
      // rename() cannot overwrite on every platform; remove the old snapshot
      // first. A crash in between simply falls back to the bundled asset.
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    } catch (error) {
      if (kDebugMode) debugPrint('[GazetteerSync] cache write failed: $error');
    }
  }

  Future<File> _cacheFile() async {
    final override = _testCacheFile;
    if (override != null) return override;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_cacheFileName');
  }

  static String _decodeBody(http.Response response) {
    final bytes = response.bodyBytes;
    if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      try {
        return utf8.decode(gzip.decode(bytes));
      } catch (_) {}
    }
    return response.body;
  }

  static String? _headerOf(Map<String, String> headers, String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  static Map<String, dynamic>? _unwrapMap(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final data = raw['data'];
    if (data is Map<String, dynamic> &&
        (data.containsKey('version') ||
            data.containsKey('entries') ||
            data.containsKey('results') ||
            data.containsKey('match') ||
            data.containsKey('sources'))) {
      return data;
    }
    return raw;
  }

  static String versionOf(Map<String, dynamic>? json) {
    if (json == null) return '';
    final value =
        json['version'] ?? json['generated_at'] ?? json['generatedAt'];
    return value?.toString().trim() ?? '';
  }

  static String _checksumOf(Map<String, dynamic>? json) {
    if (json == null) return '';
    final value = json['checksum_sha256'] ?? json['checksumSha256'];
    return value?.toString().trim() ?? '';
  }

  /// Compares two version strings (ISO-8601 timestamps or opaque monotonic
  /// strings). Returns true when [remote] is strictly newer than [local].
  static bool isRemoteNewer(String remote, String local) {
    final r = remote.trim();
    final l = local.trim();
    if (r.isEmpty) return false;
    if (l.isEmpty) return true;
    if (r == l) return false;

    final remoteDate = DateTime.tryParse(r);
    final localDate = DateTime.tryParse(l);
    if (remoteDate != null && localDate != null) {
      return remoteDate.isAfter(localDate);
    }
    return r.compareTo(l) > 0;
  }

  static String _pickNewerVersion(String a, String b) {
    if (a.isEmpty) return b;
    if (b.isEmpty) return a;
    return isRemoteNewer(a, b) ? a : b;
  }
}

