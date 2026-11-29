import { describe, expect, it } from 'vitest';
import { parseReleaseVersion, readBuildInfo } from '../scripts/build-info.mjs';
import { formatBuiltAt } from '../src/lib/format-built-at';

describe('parseReleaseVersion', () => {
  it('reads the game project version', () => {
    expect(parseReleaseVersion('[application]\nconfig/name="X"\nconfig/version="0.1.0"\n')).toBe('0.1.0');
  });

  it('returns undefined when the project has no version', () => {
    expect(parseReleaseVersion('[application]\nconfig/name="X"\n')).toBeUndefined();
  });
});

describe('formatBuiltAt', () => {
  it('shows date and minute in UTC', () => {
    expect(formatBuiltAt('2026-11-29T20:41:07.123Z')).toBe('2026-11-29 20:41 UTC');
  });
});

describe('readBuildInfo', () => {
  it('reads the project release and an ISO build time', () => {
    const info = readBuildInfo({});
    expect(info.release).toMatch(/^\d+\.\d+\.\d+/);
    expect(info.build.length).toBeGreaterThan(0);
    expect(Number.isNaN(Date.parse(info.builtAt))).toBe(false);
  });

  it('prefers the exported game build id', () => {
    expect(readBuildInfo({ PUBLIC_GAME_BUILD: 'abc1234' }).build).toBe('abc1234');
  });
});
