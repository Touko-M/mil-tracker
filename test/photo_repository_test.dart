import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mil_tracker/data/api_config.dart';
import 'package:mil_tracker/data/api_exception.dart';
import 'package:mil_tracker/data/photo_repository.dart';

/// Real response for hex 43c6d2 / registration ZK381 (2026-12-14).
const _photoJson = '''
{"photos":[{"id":"1783292",
  "thumbnail":{"src":"https://t.plnspttrs.net/03569/1783292_cee4222af4_t.jpg","size":{"width":200,"height":133}},
  "thumbnail_large":{"src":"https://t.plnspttrs.net/03569/1783292_cee4222af4_280.jpg","size":{"width":420,"height":280}},
  "link":"https://www.planespotters.net/photo/1783292/zk381-royal-air-force-eurofighter-ef-2000-typhoon-t3?utm_source=api",
  "photographer":"Noa Gwilym"}]}
''';
const _noPhotoJson = '{"photos":[]}';

void main() {
  /// Every request the repository sent, as "hex/43c6d2" or "reg/ZK381".
  late List<String> requests;

  /// Builds a repository whose fake server answers with [answer] for each
  /// lookup ("hex/..." or "reg/...").
  PlanespottersPhotoRepository repoWith(
    Future<http.Response> Function(String lookup) answer,
  ) {
    requests = [];
    return PlanespottersPhotoRepository(
      MockClient((request) {
        expect(request.headers['User-Agent'], userAgent);
        final segments = request.url.pathSegments; // pub/photos/hex/43c6d2
        final lookup = '${segments[2]}/${segments[3]}';
        requests.add(lookup);
        return answer(lookup);
      }),
    );
  }

  test(
    'hex hit: uses the hex result and does not ask by registration',
    () async {
      final repo = repoWith((_) async => http.Response(_photoJson, 200));

      final photo = await repo.findPhoto(hex: '43c6d2', registration: 'ZK381');

      expect(photo!.thumbnailUrl, endsWith('1783292_cee4222af4_280.jpg'));
      expect(photo.photographer, 'Noa Gwilym');
      expect(photo.pageUrl, startsWith('https://www.planespotters.net/photo/'));
      expect(requests, ['hex/43c6d2']);
    },
  );

  test('hex miss -> registration hit', () async {
    final repo = repoWith(
      (lookup) async => http.Response(
        lookup.startsWith('reg/') ? _photoJson : _noPhotoJson,
        200,
      ),
    );

    final photo = await repo.findPhoto(hex: '43c6d2', registration: 'ZK381');

    expect(photo?.photographer, 'Noa Gwilym');
    expect(requests, ['hex/43c6d2', 'reg/ZK381']);
  });

  group('reused hex: the photo found by hex is another aircraft', () {
    // Real case (2026-12-15): hex 3b7b4a is now F-ZBQK.
    const oldAircraft = '''
{"photos":[{"thumbnail_large":{"src":"https://example.com/old.jpg"},
  "link":"https://www.planespotters.net/photo/981094/f-zbel-douane-francaise-french-customs-service-aerospatiale-as355f-ecureuil-2?utm_source=api",
  "photographer":"Someone"}]}
''';

    test('the photo found by registration is used instead', () async {
      final repo = repoWith(
        (lookup) async => http.Response(
          lookup.startsWith('hex/') ? oldAircraft : _photoJson,
          200,
        ),
      );
      final photo = await repo.findPhoto(hex: '3b7b4a', registration: 'F-ZBQK');
      expect(photo?.photographer, 'Noa Gwilym');
      expect(requests, ['hex/3b7b4a', 'reg/F-ZBQK']);
    });

    test('no photo by registration -> none, not the wrong one', () async {
      final repo = repoWith(
        (lookup) async => http.Response(
          lookup.startsWith('hex/') ? oldAircraft : _noPhotoJson,
          200,
        ),
      );
      expect(
        await repo.findPhoto(hex: '3b7b4a', registration: 'F-ZBQK'),
        isNull,
      );
    });
  });

  test('a registration written with other dashes still matches', () async {
    final repo = repoWith((_) async => http.Response(_photoJson, 200));
    await repo.findPhoto(hex: '43c6d2', registration: 'ZK-381');
    expect(requests, ['hex/43c6d2']);
  });

  test('both miss -> null', () async {
    final repo = repoWith((_) async => http.Response(_noPhotoJson, 200));
    expect(await repo.findPhoto(hex: 'ae1f3b', registration: 'X'), isNull);
    expect(requests, hasLength(2));
  });

  test('no registration -> only the hex is tried', () async {
    final repo = repoWith((_) async => http.Response(_noPhotoJson, 200));
    expect(await repo.findPhoto(hex: 'ae1f3b'), isNull);
    expect(requests, ['hex/ae1f3b']);
  });

  test('network error throws ApiException and is not cached', () async {
    var fail = true;
    final repo = repoWith((_) async {
      if (fail) throw http.ClientException('Failed host lookup');
      return http.Response(_photoJson, 200);
    });

    await expectLater(
      repo.findPhoto(hex: '43c6d2'),
      throwsA(isA<ApiException>()),
    );

    fail = false; // network is back: the next call must try again
    expect(await repo.findPhoto(hex: '43c6d2'), isNotNull);
    expect(requests, hasLength(2));
  });

  test('server error throws ApiException', () async {
    final repo = repoWith((_) async => http.Response('', 500));
    await expectLater(
      repo.findPhoto(hex: '43c6d2'),
      throwsA(isA<ApiException>()),
    );
  });

  test('the cache prevents a second request, also for "no photo"', () async {
    final repo = repoWith(
      (lookup) async => http.Response(
        lookup == 'hex/43c6d2' ? _photoJson : _noPhotoJson,
        200,
      ),
    );

    await repo.findPhoto(hex: '43c6d2');
    await repo.findPhoto(hex: '43c6d2');
    await repo.findPhoto(hex: 'ae1f3b', registration: 'X');
    await repo.findPhoto(hex: 'ae1f3b', registration: 'X');

    expect(requests, ['hex/43c6d2', 'hex/ae1f3b', 'reg/X']);
  });

  test('two calls at the same time share one request', () async {
    final repo = repoWith((_) async => http.Response(_photoJson, 200));
    await Future.wait([
      repo.findPhoto(hex: '43c6d2'),
      repo.findPhoto(hex: '43c6d2'),
    ]);
    expect(requests, hasLength(1));
  });

  test('a registration with "+" reaches the server unchanged', () async {
    Uri? sent;
    final repo = PlanespottersPhotoRepository(
      MockClient((request) async {
        sent = request.url;
        return http.Response(_noPhotoJson, 200);
      }),
    );
    await repo.findPhoto(hex: 'unknown', registration: '54+12');
    expect(sent!.pathSegments, ['pub', 'photos', 'reg', '54+12']);
  });

  group('parsePhotoResponse', () {
    test('a photo without a photographer counts as no photo', () {
      expect(
        parsePhotoResponse(
          '{"photos":[{"thumbnail_large":{"src":"x"},"link":"y"}]}',
        ),
        isNull,
      );
    });

    test('invalid JSON throws FormatException', () {
      expect(() => parsePhotoResponse('<html>'), throwsFormatException);
    });
  });
}
