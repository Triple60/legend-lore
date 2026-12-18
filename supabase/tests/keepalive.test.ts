import { beforeAll, describe, expect, it } from 'vitest';
import { createDb, type Db } from './harness';

// The keepalive workflow calls public.keepalive() with the public key, so a
// signed-out caller has to be able to run it, and nothing more.

let db: Db;

beforeAll(async () => {
	db = await createDb();
});

describe('keepalive', () => {
	it('lets a signed-out caller write a heartbeat, keeping one row', async () => {
		const first = await db.asAnon(() => db.one('select public.keepalive() as r'));
		const second = await db.asAnon(() => db.one('select public.keepalive() as r'));
		expect(second.r.beat).toBeGreaterThan(first.r.beat);
		expect(second.r.removed).toBe(1);
		const rows = await db.asSystem(() => db.rows('select id from public.keepalive'));
		expect(rows).toEqual([{ id: second.r.beat }]);
	});

	it('does not let clients read or write the table directly', async () => {
		expect(await db.asAnon(() => db.rows('select * from public.keepalive'))).toEqual([]);
		await expect(db.asAnon(() => db.rows('insert into public.keepalive default values'))).rejects.toThrow();
		const user = await db.createUser();
		expect(await db.as(user, () => db.rows('select * from public.keepalive'))).toEqual([]);
	});
});
