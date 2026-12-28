import { describe, expect, it } from 'vitest';
import { normalizeIdentifier, normalizeMobile } from '../src/lib/identifier.ts';
import { parseRegistration } from '../src/lib/registration.ts';

describe('vehicle registration numbers', () => {
  it.each([
    ['uk 04 ab 1234', 'UK04AB1234'],
    ['UK-04-AB-1234', 'UK04AB1234'],
    ['DL 3C AB 1234', 'DL3CAB1234'],
    ['22 BH 1234 AA', '22BH1234AA'],
    ['T0726UK1234A', 'T0726UK1234A'],
    ['77 CD 12', '77CD12'],
    ['03D153874H', '03D153874H'],
    ['UKVAAB1234', 'UKVAAB1234'],
    ['UK०४AB१२३४', 'UK04AB1234'],
  ])('accepts %s', (input, number) => {
    expect(parseRegistration(input)).toMatchObject({ number, unusual: false });
  });

  it.each(['', 'ABC', '1234567', 'UK04AB1234567', 'UK04@B1234', 'ABCDEFG'])('refuses "%s"', (input) => {
    expect(parseRegistration(input)).toBeNull();
  });

  it('marks plausible but unrecognised numbers for review', () => {
    expect(parseRegistration('ZZ04AB1234')?.unusual).toBe(true);
    expect(parseRegistration('UKO4AB1234')?.unusual).toBe(true);
    expect(parseRegistration('UK04AB0000')?.unusual).toBe(true);
  });

  it('gives one vehicle one key, however its zeros are written', () => {
    const key = (s: string) => parseRegistration(s)?.key;
    expect(key('UK4AB12')).toBe(key('UK04 AB 0012'));
    expect(key('UK04AB12')).not.toBe(key('UK04AB120'));
    // Without a series the split is ambiguous, so these must stay different.
    expect(key('UK11234')).not.toBe(key('UK011234'));
  });
});

describe('login identifiers', () => {
  it('normalises mobile numbers', () => {
    for (const input of ['9876543210', '+91 98765 43210', '09876543210', '919876543210']) {
      expect(normalizeMobile(input)).toBe('9876543210');
    }
    expect(normalizeMobile('12345')).toBeNull();
    expect(normalizeIdentifier(' Ramesh.K ')).toBe('ramesh.k');
  });
});
