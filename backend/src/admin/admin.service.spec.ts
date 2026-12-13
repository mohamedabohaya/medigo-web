import { AdminService } from './admin.service';

type FakeDoc = { status: string; firebaseUid: string; name: string };

// A tiny stand-in for Firestore's chainable API — enough to drive
// AdminService's logic without needing a real Firestore/emulator.
function fakeFirestore(docs: Record<string, FakeDoc>) {
  const updates: Record<string, unknown>[] = [];
  const db = {
    collection: () => ({
      doc: (id: string) => ({ id }),
      where: () => ({
        limit: () => ({
          get: async () => ({
            docs: Object.entries(docs)
              .filter(([, d]) => d.status === 'pending')
              .map(([id, d]) => ({ id, data: () => d })),
          }),
        }),
      }),
    }),
    getAll: async (...refs: { id: string }[]) =>
      refs.map(({ id }) => {
        const d = docs[id];
        return { exists: !!d, data: () => d, id };
      }),
    batch: () => ({
      update: (ref: { id: string }, data: Record<string, unknown>) =>
        updates.push({ id: ref.id, ...data }),
      commit: async () => undefined,
    }),
  };
  return { firestore: { db }, updates };
}

function fakeEmail() {
  return { send: jest.fn().mockResolvedValue({ sent: false }) };
}

describe('AdminService', () => {
  it('approves only the pending requests among the ids given, upserts a DOCTOR user, and emails each one', async () => {
    const docs = {
      req1: { status: 'pending', firebaseUid: 'uid-1', name: 'Dr One' },
      req2: { status: 'approved', firebaseUid: 'uid-2', name: 'Dr Two' },
    };
    const { firestore, updates } = fakeFirestore(docs);
    const upsert = jest.fn().mockResolvedValue({});
    const prisma = { user: { upsert } } as any;
    const email = fakeEmail();

    const service = new AdminService(firestore as any, prisma, email as any);
    const result = await service.bulkApprove(['req1', 'req2', 'missing']);

    expect(result.processed).toEqual(['req1']);
    expect(result.skipped).toEqual([
      { id: 'req2', reason: 'Already approved' },
      { id: 'missing', reason: 'No such doctor request' },
    ]);
    expect(upsert).toHaveBeenCalledTimes(1);
    expect(upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { firebaseUid: 'uid-1' },
        update: { role: 'DOCTOR' },
      }),
    );
    expect(updates).toHaveLength(1);
    expect(updates[0]).toMatchObject({ id: 'req1', status: 'approved' });
    expect(updates[0].reviewedAt).toBeDefined();
    expect(email.send).toHaveBeenCalledTimes(1);
  });

  it('does not touch Firestore, Postgres, or email when nothing is eligible', async () => {
    const { firestore, updates } = fakeFirestore({
      req1: { status: 'rejected', firebaseUid: 'uid-1', name: 'Dr One' },
    });
    const upsert = jest.fn();
    const email = fakeEmail();
    const service = new AdminService(
      firestore as any,
      { user: { upsert } } as any,
      email as any,
    );

    const result = await service.bulkApprove(['req1']);

    expect(result.processed).toEqual([]);
    expect(result.skipped).toEqual([
      { id: 'req1', reason: 'Already rejected' },
    ]);
    expect(upsert).not.toHaveBeenCalled();
    expect(updates).toEqual([]);
    expect(email.send).not.toHaveBeenCalled();
  });

  it('skips a request whose user upsert fails, without marking it approved', async () => {
    const docs = {
      req1: { status: 'pending', firebaseUid: 'uid-1', name: 'Dr One' },
    };
    const { firestore, updates } = fakeFirestore(docs);
    const upsert = jest.fn().mockRejectedValue(new Error('db down'));

    const service = new AdminService(
      firestore as any,
      { user: { upsert } } as any,
      fakeEmail() as any,
    );
    const result = await service.bulkApprove(['req1']);

    expect(result.processed).toEqual([]);
    expect(result.skipped[0].id).toBe('req1');
    expect(updates).toEqual([]);
  });

  it('bulk-rejects pending requests with a reason, touching no Postgres data', async () => {
    const docs = {
      req1: { status: 'pending', firebaseUid: 'uid-1', name: 'Dr One' },
    };
    const { firestore, updates } = fakeFirestore(docs);
    const upsert = jest.fn();

    const service = new AdminService(
      firestore as any,
      { user: { upsert } } as any,
      fakeEmail() as any,
    );
    const result = await service.bulkReject(['req1'], 'Missing license info');

    expect(result.processed).toEqual(['req1']);
    expect(upsert).not.toHaveBeenCalled();
    expect(updates).toHaveLength(1);
    expect(updates[0]).toMatchObject({
      id: 'req1',
      status: 'rejected',
      rejectionReason: 'Missing license info',
    });
    expect(updates[0].reviewedAt).toBeDefined();
  });
});
