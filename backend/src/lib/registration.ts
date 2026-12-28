export interface Registration {
  /** Uppercase, no separators. This is what people see. */
  number: string;
  /** Canonical form that duplicates are matched on. */
  key: string;
  /** Plausible, but not a recognised Indian format: sent for closer review. */
  unusual: boolean;
}

const STATES = new Set(
  ('AN AP AR AS BR CG CH DD DL DN GA GJ HP HR JH JK KA KL LA LD MH ML MN MP MZ NL OD OR PB PY RJ ' +
    'SK TG TN TR TS UA UK UP WB').split(' '),
);

const STANDARD = /^([A-Z]{2})(\d{1,2})([A-Z]{0,3})(\d{1,4})$/;
const OTHER_FORMATS = [
  /^\d{2}BH\d{4}[A-Z]{1,2}$/, // Bharat series: 22BH1234AA
  /^T\d{4}[A-Z]{2}\d{4}[A-Z]{0,2}$/, // Temporary: T0726UK1234A
  /^[A-Z]{2}VA[A-Z]{2}\d{4}$/, // Vintage: UKVAAB1234
  /^\d{1,3}(CD|CC|UN)\d{1,4}$/, // Diplomatic: 77CD12
  /^\d{2}[A-Z]\d{5,6}[A-Z]$/, // Defence: 03D153874H
];

const toAsciiDigits = (s: string) =>
  s.replace(/[\u0966-\u096f]/g, (d) => String(d.charCodeAt(0) - 0x0966));

/** Returns null when the text cannot be a registration number. */
export function parseRegistration(input: string): Registration | null {
  const number = toAsciiDigits(input).toUpperCase().replace(/[\s\-.·•]/g, '');
  if (!/^[A-Z0-9]{4,12}$/.test(number) || !/\d/.test(number) || !/[A-Z]/.test(number)) return null;

  const match = STANDARD.exec(number);
  if (match) {
    const [, state = '', district = '', series = '', serial = ''] = match;
    // With no series letters the split between district and serial is ambiguous
    // (UK1 1234 or UK11 234), so keep the digits exactly as written.
    const key = series
      ? `${state}${district.padStart(2, '0')}${series}${serial.padStart(4, '0')}`
      : number;
    return { number, key, unusual: !STATES.has(state) || Number(serial) === 0 };
  }
  return { number, key: number, unusual: !OTHER_FORMATS.some((format) => format.test(number)) };
}
