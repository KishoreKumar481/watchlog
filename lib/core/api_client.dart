import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiClient { // Projects notes / 1. watchlog / 2. api_client.dart
  late final Dio _dio;
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  ApiClient._internal() {
    final baseUrl =
        dotenv.env['API_BASE_URL'] ?? 'https://api.themoviedb.org/3';
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(RetryInterceptor(dio: _dio));
  }

  String get _tmdbKey => dotenv.env['TMDB_API_KEY'] ?? '';
  String get _omdbKey => dotenv.env['OMDB_API_KEY'] ?? '';

  bool get _isProxy =>
      dotenv.env['API_BASE_URL']?.contains('workers.dev') ?? false;

  Future<Map<String, dynamic>> tmdbGet(
    String path, {
    Map<String, dynamic>? params,
  }) async {
    final queryParams = params ?? <String, dynamic>{};
    if (!_isProxy) queryParams['api_key'] = _tmdbKey;
    queryParams['language'] = queryParams['language'] ?? 'en-US';

    final response = await _dio.get(
      path.startsWith('http') ? path : '/3$path',
      queryParameters: queryParams,
    );
    return response.data;
  }

  Future<Map<String, dynamic>> omdbGet(Map<String, dynamic> params) async {
    if (_isProxy) {
      final response = await _dio.get('/omdb', queryParameters: params);
      return response.data;
    }
    params['apikey'] = _omdbKey;
    final response = await _dio.get(
      'https://www.omdbapi.com',
      queryParameters: params,
    );
    return response.data;
  }
}

class RetryInterceptor extends Interceptor {
  final Dio dio;
  final int maxRetries;

  RetryInterceptor({required this.dio, this.maxRetries = 2});

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (_shouldRetry(err) &&
        (err.requestOptions.extra['retryCount'] ?? 0) < maxRetries) { // extra is a map
      final retryCount = (err.requestOptions.extra['retryCount'] ?? 0) + 1;
      try {
        final options = err.requestOptions.copyWith( // copyWith clones the original request and sends request with updated retryCount
          extra: {'retryCount': retryCount},
        );
        await Future.delayed(Duration(seconds: retryCount));
        final response = await dio.fetch(options);
        handler.resolve(response);
        return;
      } catch (_) {}
    }
    if (err.response?.statusCode == 429 &&
        err.requestOptions.baseUrl.contains('workers.dev')) {
      handler.next(DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        message:
            'Daily API limit reached. The proxy resets at midnight UTC (5:30 AM IST). Please try again later.',
      ));
      return;
    }
    handler.next(err);
  }

  bool _shouldRetry(DioException err) {
    return err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        (err.response?.statusCode ?? 0) >= 500;
  }
}
