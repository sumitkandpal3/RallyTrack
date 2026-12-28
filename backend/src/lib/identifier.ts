/** Ten-digit Indian mobile number, or null. Accepts +91, 91 and 0 prefixes. */
export function normalizeMobile(input: string): string | null {
  const digits = input.replace(/[\s()-]/g, '').replace(/^(\+?91|0)(?=\d{10}$)/, '');
  return /^[6-9]\d{9}$/.test(digits) ? digits : null;
}

export function normalizeIdentifier(input: string): string {
  return normalizeMobile(input) ?? input.trim().toLowerCase();
}
