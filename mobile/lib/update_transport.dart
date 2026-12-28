import 'dart:io';

const updateNetworkTimeout = Duration(seconds: 20);

final officialUpdateManifest = Uri.parse(
  'https://download.wust.club/wiki/latest.json',
);
const _releasePath = '/wust-wiki/android/-/releases/download/';
final _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');
const _supportedAbis = {'arm64-v8a', 'x86_64'};

/// The v1 manifest must remain directly downloadable by older installations.
/// A mirror may only substitute the identical, versioned official APK.
Uri? cnbApkUri(
  Uri manifest,
  String package,
  Uri original,
  String version,
  String abi,
) {
  if (manifest != officialUpdateManifest ||
      package != 'com.wustacm.wiki' ||
      !_supportedAbis.contains(abi) ||
      !_versionPattern.hasMatch(version)) {
    return null;
  }
  final file = 'WUST-Wiki-$version-$abi.apk';
  if (original != manifest.resolve('$version/$file')) return null;
  return Uri.https('cnb.cool', '${_releasePath}android-v$version/$file');
}

bool _isCnbRelease(Uri uri) =>
    uri.scheme == 'https' &&
    uri.authority == 'cnb.cool' &&
    !uri.hasQuery &&
    !uri.hasFragment &&
    uri.path.startsWith(_releasePath) &&
    RegExp(r'^android-v(\d+\.\d+\.\d+)/WUST-Wiki-\1-(?:arm64-v8a|x86_64)\.apk$')
        .hasMatch(uri.path.substring(_releasePath.length));

Future<HttpClientResponse> _apkRequest(
  HttpClient client,
  Uri uri,
  int offset,
) async {
  if (!_isCnbRelease(uri)) return _request(client, uri, offset: offset);
  // Only this release endpoint can redirect, and only once. Obtain a fresh
  // expiring URL on every resume. Never persist it or send account headers.
  const timeout = Duration(seconds: 8);
  final response = await _request(
    client,
    uri,
    offset: offset,
    timeout: timeout,
  );
  if (response.statusCode != HttpStatus.found) return response;
  final target = await _assetLocation(response);
  return _request(client, target, offset: offset, timeout: timeout);
}

// Resolve one short-lived URL per batch, never one redirect per worker.
Future<Uri> resolveApkBatch(HttpClient client, Uri uri) async {
  if (!_isCnbRelease(uri)) return uri;
  final response = await _request(
    client,
    uri,
    timeout: const Duration(seconds: 8),
  );
  if (response.statusCode != HttpStatus.found) {
    throw HttpException('CNB release HTTP ${response.statusCode}');
  }
  return _assetLocation(response);
}

Future<Uri> _assetLocation(HttpClientResponse response) async {
  await response.listen((_) {}).cancel();
  final locations = response.headers[HttpHeaders.locationHeader];
  final target = locations != null && locations.length == 1
      ? Uri.tryParse(locations.single)
      : null;
  if (target == null ||
      target.scheme != 'https' ||
      target.authority != 'asset.cnb.cool' ||
      target.hasFragment ||
      !RegExp(r'^/assets/t/[a-zA-Z0-9_-]+$').hasMatch(target.path)) {
    throw const HttpException('Unexpected CNB asset location');
  }
  return target;
}

class RangeNotSupported extends HttpException {
  const RangeNotSupported() : super('Bounded APK ranges unavailable');
}

Future<HttpClientResponse> openApkRange(
  HttpClient client,
  Uri source, {
  required int start,
  required int end,
  required int size,
}) async {
  final response = await _request(
    client,
    source,
    offset: start,
    end: end,
    timeout: source.host == 'asset.cnb.cool'
        ? const Duration(seconds: 8)
        : updateNetworkTimeout,
  );
  if (response.statusCode == HttpStatus.ok ||
      response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
    await response.listen((_) {}).cancel();
    throw const RangeNotSupported();
  }
  if (response.statusCode != HttpStatus.partialContent) {
    throw HttpException('APK range HTTP ${response.statusCode}');
  }
  if (response.headers.value(HttpHeaders.contentRangeHeader)?.toLowerCase() !=
      'bytes $start-$end/$size') {
    throw const FormatException('APK content range mismatch');
  }
  _validateBody(response, end - start + 1);
  return response;
}

Future<HttpClientResponse> openUpdateResponse(
  HttpClient client,
  Uri uri,
) async {
  final response = await _request(client, uri);
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('HTTP ${response.statusCode}', uri: uri);
  }
  return response;
}

Future<({HttpClientResponse response, int start})> openApkResponse(
  HttpClient client,
  Uri uri, {
  required int offset,
  required int size,
}) async {
  var response = await _apkRequest(client, uri, offset);
  if (offset > 0 &&
      response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
    await response.listen((_) {}).cancel();
    response = await _apkRequest(client, uri, 0);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
  }

  final start = switch (response.statusCode) {
    HttpStatus.ok => 0,
    HttpStatus.partialContent when offset > 0 => offset,
    _ => throw HttpException('HTTP ${response.statusCode}', uri: uri),
  };
  if (start > 0 &&
      response.headers.value(HttpHeaders.contentRangeHeader)?.toLowerCase() !=
          'bytes $start-${size - 1}/$size') {
    throw const FormatException('APK content range mismatch');
  }
  _validateBody(response, size - start);
  return (response: response, start: start);
}

void _validateBody(HttpClientResponse response, int expected) {
  final encoding = response.headers.value(HttpHeaders.contentEncodingHeader);
  if ((encoding != null && encoding.toLowerCase() != 'identity') ||
      (response.contentLength >= 0 && response.contentLength != expected)) {
    throw const FormatException('APK response encoding or size mismatch');
  }
}

Future<HttpClientResponse> _request(
  HttpClient client,
  Uri uri, {
  int offset = 0,
  int? end,
  Duration timeout = updateNetworkTimeout,
}) async {
  final request = await client.getUrl(uri).timeout(timeout);
  request.followRedirects = false;
  request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
  if (offset > 0 || end != null) {
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-${end ?? ""}');
  }
  return request.close().timeout(timeout);
}
