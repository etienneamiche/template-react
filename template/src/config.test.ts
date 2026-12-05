import { describe, expect, it } from 'vitest';
import { readConfig } from './config';

describe('readConfig', () => {
  it('accepts a valid configuration', () => {
    expect(readConfig({ environment: 'staging' })).toEqual({
      ok: true,
      config: { environment: 'staging' },
    });
  });

  it('lists what is wrong in an invalid one, or a missing one', () => {
    const invalid = readConfig({ environment: 'moon' });
    expect(invalid.ok).toBe(false);
    expect(!invalid.ok && invalid.issues[0]).toMatch(/^environment : /);
    expect(readConfig(undefined).ok).toBe(false);
  });
});
