/**
 * Creates an administrator, or resets the password of an existing one.
 *
 *   node dist/cli/create-admin.js --username leader --name "Full Name" [--mobile 98...]
 *
 * The password is asked for, or read from ADMIN_PASSWORD, never from an argument:
 * arguments end up in shell history and process lists.
 */
import { createInterface } from 'node:readline';
import { Writable } from 'node:stream';
import { parseArgs } from 'node:util';
import { db } from '../db.ts';
import { normalizeMobile } from '../lib/identifier.ts';
import { hashPassword, passwordSchema } from '../lib/password.ts';
import { endAllSessions } from '../modules/auth.ts';

function fail(message: string): never {
  console.error(message);
  process.exit(1);
}

function askHidden(question: string): Promise<string> {
  process.stdout.write(question);
  const silent = new Writable({ write: (_chunk, _encoding, done) => done() });
  const reader = createInterface({ input: process.stdin, output: silent, terminal: process.stdin.isTTY });
  return new Promise((resolve) => {
    reader.question('', (answer) => {
      reader.close();
      process.stdout.write('\n');
      resolve(answer);
    });
  });
}

const { values } = parseArgs({
  options: { username: { type: 'string' }, name: { type: 'string' }, mobile: { type: 'string' } },
});
const username = values.username?.trim().toLowerCase() ?? '';
if (!/^[a-z][a-z0-9._]{2,39}$/.test(username)) {
  fail('Give --username with 3-40 letters, numbers, dots or underscores, starting with a letter.');
}
const mobile = values.mobile ? normalizeMobile(values.mobile) : undefined;
if (mobile === null) fail('--mobile must be a 10-digit Indian mobile number.');

const existing = await db.user.findUnique({ where: { username } });
if (existing && existing.role !== 'ADMIN') fail('That username belongs to a mandal president.');
if (!existing && !values.name?.trim()) fail('Give --name for a new administrator.');

const password = process.env.ADMIN_PASSWORD ?? (await askHidden('Password (at least 8 characters): '));
if (!passwordSchema.safeParse(password).success) fail('The password must have 8 to 128 characters.');
const passwordHash = await hashPassword(password);

if (existing) {
  await db.$transaction(async (tx) => {
    await endAllSessions(tx, existing.id);
    await tx.user.update({
      where: { id: existing.id },
      data: { passwordHash, isActive: true, name: values.name?.trim() || undefined, mobile },
    });
  });
  console.log(`Administrator "${username}" updated. Earlier sessions have ended.`);
} else {
  await db.user.create({
    data: { username, name: values.name?.trim() ?? '', mobile, passwordHash, role: 'ADMIN' },
  });
  console.log(`Administrator "${username}" created.`);
}
await db.$disconnect();
