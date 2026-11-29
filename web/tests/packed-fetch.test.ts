// @vitest-environment node
import { beforeAll, describe, expect, it } from 'vitest';
import source from '../game-shell/packed-fetch.js?raw';

type Fetch = (input: string, init?: { method?: string }) => Promise<Response>;

// Runs the shell script against a fake window whose native fetch is `native`.
function install(native: Fetch, overrides: Record<string, unknown> = {}) {
  const scope: Record<string, unknown> = {
    fetch: native,
    Response,
    DecompressionStream,
    ...overrides,
  };
  new Function('window', source)(scope);
  return scope.fetch as Fetch;
}

const bytes: Uint8Array<ArrayBuffer> = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 7, 7, 7, 7]);
let gz: Uint8Array<ArrayBuffer>;

async function gzip(data: Uint8Array<ArrayBuffer>): Promise<Uint8Array<ArrayBuffer>> {
  const stream = new Blob([data]).stream().pipeThrough(new CompressionStream('gzip'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

beforeAll(async () => {
  gz = await gzip(bytes);
});

describe('packed-fetch', () => {
  it('fetches the .gz and hands back the unpacked bytes', async () => {
    const calls: string[] = [];
    const fetched = install(async (url) => {
      calls.push(url);
      return new Response(gz, { status: 200 });
    });
    const response = await fetched('index.wasm');
    expect(calls).toEqual(['index.wasm.gz']);
    expect(response.headers.get('content-type')).toBe('application/wasm');
    expect(new Uint8Array(await response.arrayBuffer())).toEqual(bytes);
  });

  it('serves .pck as binary and keeps a version query', async () => {
    const calls: string[] = [];
    const fetched = install(async (url) => {
      calls.push(url);
      return new Response(gz, { status: 200 });
    });
    const response = await fetched('/game/abc/index.pck?v=2');
    expect(calls).toEqual(['/game/abc/index.pck.gz?v=2']);
    expect(response.headers.get('content-type')).toBe('application/octet-stream');
  });

  it('does not unpack twice when the host already removed the gzip', async () => {
    const fetched = install(async () =>
      new Response(bytes, { status: 200, headers: { 'Content-Encoding': 'gzip' } }),
    );
    const response = await fetched('index.wasm');
    expect(new Uint8Array(await response.arrayBuffer())).toEqual(bytes);
  });

  it('falls back to the plain file when the .gz is missing', async () => {
    const calls: string[] = [];
    const fetched = install(async (url) => {
      calls.push(url);
      return url.endsWith('.gz') ? new Response('', { status: 404 }) : new Response(bytes, { status: 200 });
    });
    const response = await fetched('index.wasm');
    expect(calls).toEqual(['index.wasm.gz', 'index.wasm']);
    expect(new Uint8Array(await response.arrayBuffer())).toEqual(bytes);
  });

  it('falls back to the plain file when the .gz request fails', async () => {
    const calls: string[] = [];
    const fetched = install(async (url) => {
      calls.push(url);
      if (url.endsWith('.gz')) throw new TypeError('network');
      return new Response(bytes, { status: 200 });
    });
    await fetched('index.pck');
    expect(calls).toEqual(['index.pck.gz', 'index.pck']);
  });

  it('leaves every other request alone', async () => {
    const calls: string[] = [];
    const fetched = install(async (url) => {
      calls.push(url);
      return new Response('ok');
    });
    await fetched('index.js');
    await fetched('index.wasm', { method: 'POST' });
    await fetched('other/myindex.wasm');
    expect(calls).toEqual(['index.js', 'index.wasm', 'other/myindex.wasm']);
  });

  it('does nothing when the browser cannot unpack gzip', async () => {
    const native: Fetch = async () => new Response('ok');
    const scope: Record<string, unknown> = { fetch: native, Response };
    new Function('window', source)(scope);
    expect(scope.fetch).toBe(native);
  });
});
