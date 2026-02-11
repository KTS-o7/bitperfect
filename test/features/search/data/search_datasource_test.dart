import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:dio/dio.dart';
import 'package:bitperfect/features/search/data/search_datasource.dart';
import 'package:bitperfect/core/network/failover_client.dart';

class MockFailoverClient extends Mock implements FailoverClient {}

class FakeRequestOptions extends Fake implements RequestOptions {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeRequestOptions());
  });

  group('SearchRemoteDatasource', () {
    late MockFailoverClient mockClient;
    late SearchRemoteDatasource datasource;

    setUp(() {
      mockClient = MockFailoverClient();
      datasource = SearchRemoteDatasource(client: mockClient);
    });

    test(
      'searchTracks throws FormatException when response data is null',
      () async {
        when(
          () => mockClient.get<Map<String, dynamic>>(
            any(),
            queryParameters: any(named: 'queryParameters'),
          ),
        ).thenAnswer(
          (_) async => Response(
            data: null,
            requestOptions: RequestOptions(path: '/search/tracks'),
            statusCode: 200,
          ),
        );

        expect(
          () => datasource.searchTracks('test', limit: 20, offset: 0),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'searchAlbums throws FormatException when response data is null',
      () async {
        when(
          () => mockClient.get<Map<String, dynamic>>(
            any(),
            queryParameters: any(named: 'queryParameters'),
          ),
        ).thenAnswer(
          (_) async => Response(
            data: null,
            requestOptions: RequestOptions(path: '/search/albums'),
            statusCode: 200,
          ),
        );

        expect(
          () => datasource.searchAlbums('test', limit: 20, offset: 0),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'searchArtists throws FormatException when response data is null',
      () async {
        when(
          () => mockClient.get<Map<String, dynamic>>(
            any(),
            queryParameters: any(named: 'queryParameters'),
          ),
        ).thenAnswer(
          (_) async => Response(
            data: null,
            requestOptions: RequestOptions(path: '/search/artists'),
            statusCode: 200,
          ),
        );

        expect(
          () => datasource.searchArtists('test', limit: 20, offset: 0),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });
}
