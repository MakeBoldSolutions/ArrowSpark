// Loads the engine and game data from gzip copies, unpacked in the browser.
//
// The static host does not compress `.wasm` or `.pck` files, so the export step writes
// `index.wasm.gz` and `index.pck.gz` beside them. This script wraps `fetch` so that when the
// engine asks for `index.wasm` or `index.pck`, the smaller `.gz` is downloaded and unpacked as it
// arrives; the engine sees the same bytes either way. Anything that goes wrong (no
// DecompressionStream, a missing `.gz`, a network error) falls back to the plain file.
(function (scope) {
  'use strict';

  var PACKED_FILE = /(^|\/)index\.(wasm|pck)$/;

  if (typeof scope.fetch !== 'function' || typeof scope.DecompressionStream !== 'function') {
    return;
  }

  var nativeFetch = scope.fetch.bind(scope);

  function requestPath(input) {
    var url = typeof input === 'string' ? input : input && input.url;
    if (typeof url !== 'string') return null;
    return url.split(/[?#]/)[0];
  }

  function isPlainGet(input, init) {
    var method = (init && init.method) || (input && input.method) || 'GET';
    return String(method).toUpperCase() === 'GET';
  }

  scope.fetch = function (input, init) {
    var path = requestPath(input);
    if (!path || !PACKED_FILE.test(path) || !isPlainGet(input, init)) {
      return nativeFetch(input, init);
    }
    var original = typeof input === 'string' ? input : input.url;
    var query = original.slice(path.length);
    return nativeFetch(path + '.gz' + query, init).then(
      function (response) {
        if (!response.ok || !response.body) {
          return nativeFetch(input, init);
        }
        // A host that already undid the gzip (Content-Encoding) sends the real bytes.
        var encoding = response.headers.get('content-encoding');
        var body = encoding && encoding !== 'identity'
          ? response.body
          : response.body.pipeThrough(new scope.DecompressionStream('gzip'));
        var type = /\.wasm$/.test(path) ? 'application/wasm' : 'application/octet-stream';
        return new scope.Response(body, { status: 200, headers: { 'Content-Type': type } });
      },
      function () {
        return nativeFetch(input, init);
      },
    );
  };
}(window));
