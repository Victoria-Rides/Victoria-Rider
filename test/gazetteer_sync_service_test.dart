import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vtrides/core/config/api_config.dart';
import 'package:vtrides/core/services/benue_gazetteer.dart';
import 'package:vtrides/core/services/gazetteer_sync_service.dart';
import 'package:vtrides/core/services/geoapify_geocoding_service.dart';
import 'package:vtrides/core/services/mapbox_geocoding_service.dart';
import 'package:vtrides/core/services/place_search_service.dart';

Map<String, dynamic> _snapshotPayload({
  required String version,
  String entryName = 'New Backend Landmark',
}) => {
  'schema_version': 1,
  'version': version,
  'generated_at': '2026-10-05T12:12:33Z',
  'state': 'Benue',
  'towns': ['Makurdi', 'Gboko', 'Otukpo', 'Katsina-Ala', 'Vandeikya'],
  'entry_count': 1,
  'sources': [
    {
      'name': 'geonames',
      'license': 'CC BY 4.0',
      'url': 'https://www.geonames.org/',
      'attribution': 'GeoNames geographical database',
    },
  ],
  'entries': [
    {
      'name': entryName,
      'aliases': ['Backend Alias'],
      'locality': 'Makurdi',
      'category': 'landmark',
      'lat': 7.731,
      'lng': 8.532,
      'verified': true,
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File cacheFile;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('vr_gazetteer_rider_test_');
    cacheFile = File('${tempDir.path}${Platform.pathSeparator}gazetteer.json');
    GazetteerSyncService.resetForTesting();
    GazetteerSyncService.setTestCacheFile(cacheFile);
    BenueGazetteer.debugResetCache();
  });

  tearDown(() async {
    GazetteerSyncService.resetForTesting();
    BenueGazetteer.debugResetCache();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('GazetteerSyncService version & snapshot flow', () {
    test(
      'downloads gzipped snapshot when /version is newer than local cache',
      () async {
        final hits = <String>[];
        String? snapshotAcceptEncoding;

        GazetteerSyncService.setTestClient(
          MockClient((request) async {
            hits.add(request.url.path);
            if (request.url.toString() == ApiConfig.placesGazetteerVersion) {
              return http.Response(
                jsonEncode({
                  'version': '2026-10-23T15:30:00Z',
                  'generated_at': '2026-10-05T12:12:33Z',
                  'entry_count': 2025,
                  'checksum_sha256':
                      '8064c57c3d231a47814b7e80f295ee396ea4d214a1a5b672728f23ca9525e985',
                  'snapshot_url': '/api/v1/places/gazetteer',
                }),
                200,
                headers: {'etag': '"ver-2026-10-23"'},
              );
            }
            if (request.url.toString() == ApiConfig.placesGazetteer) {
              snapshotAcceptEncoding = request.headers['Accept-Encoding'];
              final compressed = gzip.encode(
                utf8.encode(
                  jsonEncode(
                    _snapshotPayload(version: '2026-10-23T15:30:00Z'),
                  ),
                ),
              );
              return http.Response.bytes(
                compressed,
                200,
                headers: {
                  'content-type': 'application/json',
                  'content-encoding': 'gzip',
                  'etag': '"snap-2026-10-23"',
                },
              );
            }
            return http.Response('Not Found', 404);
          }),
        );

        final synced = await GazetteerSyncService.instance.syncIfStale(
          knownVersion: '2026-10-05T12:12:33Z',
        );

        expect(synced, isNotNull);
        expect(synced!['version'], '2026-10-23T15:30:00Z');
        expect(snapshotAcceptEncoding, 'gzip');
        expect(hits, [
          '/api/v1/places/gazetteer/version',
          '/api/v1/places/gazetteer',
        ]);

        // Verify cache was persisted on disk
        final cached = await GazetteerSyncService.instance.readCache();
        expect(cached, isNotNull);
        expect(cached!['version'], '2026-10-23T15:30:00Z');
      },
    );

    test(
      'skips snapshot download when /version matches local version & checksum',
      () async {
        SharedPreferences.setMockInitialValues({
          'vr_gazetteer_version': '2026-10-23T15:30:00Z',
          'vr_gazetteer_checksum':
              '8064c57c3d231a47814b7e80f295ee396ea4d214a1a5b672728f23ca9525e985',
        });

        final hits = <String>[];
        GazetteerSyncService.setTestClient(
          MockClient((request) async {
            hits.add(request.url.path);
            if (request.url.toString() == ApiConfig.placesGazetteerVersion) {
              return http.Response(
                jsonEncode({
                  'version': '2026-10-23T15:30:00Z',
                  'generated_at': '2026-10-05T12:12:33Z',
                  'entry_count': 2025,
                  'checksum_sha256':
                      '8064c57c3d231a47814b7e80f295ee396ea4d214a1a5b672728f23ca9525e985',
                  'snapshot_url': '/api/v1/places/gazetteer',
                }),
                200,
              );
            }
            return http.Response('Should not download', 500);
          }),
        );

        final synced = await GazetteerSyncService.instance.syncIfStale(
          knownVersion: '2026-10-23T15:30:00Z',
        );
        expect(synced, isNull);
        expect(hits, ['/api/v1/places/gazetteer/version']);
      },
    );

    test(
      'handles 304 Not Modified on /version without downloading snapshot',
      () async {
        SharedPreferences.setMockInitialValues({
          'vr_gazetteer_version': '2026-10-23T15:30:00Z',
          'vr_gazetteer_version_etag': '"ver-etag-1"',
        });

        final hits = <String>[];
        String? sentIfNoneMatch;
        GazetteerSyncService.setTestClient(
          MockClient((request) async {
            hits.add(request.url.path);
            sentIfNoneMatch = request.headers['If-None-Match'];
            return http.Response('', 304);
          }),
        );

        final synced = await GazetteerSyncService.instance.syncIfStale();
        expect(synced, isNull);
        expect(sentIfNoneMatch, '"ver-etag-1"');
        expect(hits, ['/api/v1/places/gazetteer/version']);
      },
    );

    test('throttles version checks to a 6-hour interval', () async {
      SharedPreferences.setMockInitialValues({
        'vr_gazetteer_last_check': DateTime.now()
            .subtract(const Duration(hours: 2))
            .toIso8601String(),
      });

      final hits = <String>[];
      GazetteerSyncService.setTestClient(
        MockClient((request) async {
          hits.add(request.url.path);
          return http.Response('{}', 200);
        }),
      );

      final result = await GazetteerSyncService.instance.syncIfStale();
      expect(result, isNull);
      expect(hits, isEmpty);
    });
  });

  group('BenueGazetteer cache preference', () {
    test('prefers cached snapshot when newer than bundled asset', () async {
      await cacheFile.writeAsString(
        jsonEncode(
          _snapshotPayload(
            version: '2099-01-01T00:00:00Z',
            entryName: 'Future Makurdi Hub',
          ),
        ),
      );
      SharedPreferences.setMockInitialValues({
        'vr_gazetteer_last_check': DateTime.now().toIso8601String(),
      });

      final gazetteer = await BenueGazetteer.load();
      expect(gazetteer.version, '2099-01-01T00:00:00Z');
      final matches = gazetteer.search('Future Makurdi');
      expect(matches, isNotEmpty);
      expect(matches.first.shortName, 'Future Makurdi Hub');
    });
  });

  group('Gazetteer /search, /reverse, and /attribution endpoints', () {
    test('searchRemote parses results and strongMatch metadata', () async {
      GazetteerSyncService.setTestClient(
        MockClient((request) async {
          expect(request.url.path, '/api/v1/places/gazetteer/search');
          expect(request.url.queryParameters['q'], 'wur');
          expect(request.url.queryParameters['limit'], '6');
          return http.Response(
            jsonEncode({
              'query': 'wur',
              'normalizedQuery': 'wur',
              'results': [
                {
                  'id': 'ng-benue-makurdi-wurukum',
                  'name': 'Wurukum (Low Level)',
                  'placeName': 'Wurukum (Low Level), Makurdi, Benue, Nigeria',
                  'shortName': 'Wurukum (Low Level)',
                  'locality': 'Makurdi',
                  'category': 'district',
                  'lat': 7.7322,
                  'lng': 8.5245,
                  'score': 1,
                },
              ],
              'meta': {
                'count': 1,
                'bestScore': 1,
                'strongMatch': true,
                'limit': 6,
              },
            }),
            200,
          );
        }),
      );

      final response = await GazetteerSyncService.instance.searchRemote(
        'wur',
        proximity: const LatLng(7.73, 8.52),
      );
      expect(response, isNotNull);
      expect(response!.strongMatch, isTrue);
      expect(response.bestScore, 1);
      expect(response.results.single.shortName, 'Wurukum (Low Level)');
    });

    test('reverseRemote parses match and handles null match', () async {
      GazetteerSyncService.setTestClient(
        MockClient((request) async {
          expect(request.url.path, '/api/v1/places/gazetteer/reverse');
          final lat = double.parse(request.url.queryParameters['lat']!);
          if (lat > 8.0) {
            return http.Response(
              jsonEncode({'match': null, 'placeName': null, 'entry': null}),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'match': 'exact',
              'placeName': 'High Level, Makurdi, Benue, Nigeria',
              'shortName': 'High Level',
              'location': {'lat': 7.74, 'lng': 8.517},
              'distanceMeters': 12.0,
            }),
            200,
          );
        }),
      );

      final hit = await GazetteerSyncService.instance.reverseRemote(
        const LatLng(7.74, 8.517),
      );
      expect(hit, isNotNull);
      expect(hit!.shortName, 'High Level');

      final miss = await GazetteerSyncService.instance.reverseRemote(
        const LatLng(9.0, 9.0),
      );
      expect(miss, isNull);
    });

    test('fetchAttribution parses remote attribution and falls back offline', () async {
      GazetteerSyncService.setTestClient(
        MockClient((request) async {
          expect(request.url.path, '/api/v1/places/gazetteer/attribution');
          return http.Response(
            jsonEncode({
              'sources': [
                {
                  'name': 'overture',
                  'license': 'CDLA Permissive 2.0',
                  'url': 'https://overturemaps.org/',
                  'attribution': 'Overture Maps Foundation Places',
                },
              ],
            }),
            200,
          );
        }),
      );

      final remoteSources =
          await GazetteerSyncService.instance.fetchAttribution();
      expect(remoteSources, isNotEmpty);
      expect(remoteSources.first.name, 'overture');
      expect(remoteSources.first.license, 'CDLA Permissive 2.0');

      // Simulate offline failure -> falls back to bundled/cached sources
      GazetteerSyncService.setTestClient(
        MockClient((_) async => http.Response('Offline', 503)),
      );
      final fallbackSources =
          await GazetteerSyncService.instance.fetchAttribution();
      expect(fallbackSources, isNotEmpty);
    });

    test(
      'PlaceSearchService uses remote gazetteer fallback when local is empty',
      () async {
        final providerHits = <String>[];
        final service = PlaceSearchService(
          mapbox: MapboxGeocodingService(
            client: MockClient((req) async {
              providerHits.add(req.url.host);
              return http.Response('{"features":[]}', 200);
            }),
          ),
          geoapify: GeoapifyGeocodingService(
            client: MockClient((req) async {
              providerHits.add(req.url.host);
              return http.Response('{"results":[]}', 200);
            }),
          ),
          loadGazetteer: () async => BenueGazetteer(const []),
          remoteGazetteerSearch: (q, {proximity, limit = 6}) async =>
              const GazetteerRemoteSearchResponse(
                results: [],
                bestScore: 99,
                strongMatch: false,
              ),
        );

        await service.search('unknown place');
        expect(providerHits, isNotEmpty);
      },
    );
  });
}

