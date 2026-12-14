import { AdminService } from './admin.service';

type FakeRequest = {
  status: string;
  userId: string;
  user: { id: string; email: string | null };
};

// A tiny stand-in for PrismaService — enough to drive AdminService's logic
// without needing a real database.
function fakePrisma(requests: Record<string, FakeRequest>) {
  const requestUpdates: Record<string, unknown>[] = [];
  const userUpdates: Record<string, unknown>[] = [];

  const prisma = {
    doctorRequest: {
      findMany: async ({ where }: any) => {
        const ids: string[] = where.id ? where.id.in : Object.keys(requests);
        return ids
          .filter((id) => requests[id])
          .map((id) => ({ id, ...requests[id] }));
      },
      update: async ({ where, data }: any) => {
        requestUpdates.push({ id: where.id, ...data });
        Object.assign(requests[where.id], data);
        return { id: where.id, ...requests[where.id] };
      },
      updateMany: async ({ where, data }: any) => {
        const ids: string[] = where.id.in;
        const matched = ids.filter((id) => requests[id]);
        for (const id of matched) {
          requestUpdates.push({ id, ...data });
          Object.assign(requests[id], data);
        }
        return { count: matched.length };
      },
    },
    user: {
      update: async ({ where, data }: any) => {
        userUpdates.push({ id: where.id, ...data });
        return { id: where.id, ...data };
      },
    },
    // Real Prisma's $transaction is atomic — if one operation fails, none
    // of them take effect. Simulate that by snapshotting state before the
    // callback runs and restoring it if the callback throws.
    $transaction: async (fn: (tx: typeof prisma) => Promise<unknown>) => {
      const snapshot = JSON.parse(JSON.stringify(requests));
      const requestLen = requestUpdates.length;
      const userLen = userUpdates.length;
      try {
        return await fn(prisma);
      } catch (err) {
        Object.keys(requests).forEach((k) => delete requests[k]);
        Object.assign(requests, snapshot);
        requestUpdates.length = requestLen;
        userUpdates.length = userLen;
        throw err;
      }
    },
  };

  return { prisma, requestUpdates, userUpdates };
}

function fakeEmail() {
  return { send: jest.fn().mockResolvedValue({ sent: false }) };
}

describe('AdminService', () => {
  it('approves only the pending requests among the ids given, sets the user role to DOCTOR, and emails each one', async () => {
    const requests: Record<string, FakeRequest> = {
      req1: { status: 'pending', userId: 'u1', user: { id: 'u1', email: 'one@example.com' } },
      req2: { status: 'approved', userId: 'u2', user: { id: 'u2', email: 'two@example.com' } },
    };
    const { prisma, requestUpdates, userUpdates } = fakePrisma(requests);
    const email = fakeEmail();

    const service = new AdminService(prisma as any, email as any);
    const result = await service.bulkApprove(['req1', 'req2', 'missing']);

    expect(result.processed).toEqual(['req1']);
    expect(result.skipped).toEqual([
      { id: 'req2', reason: 'Already approved' },
      { id: 'missing', reason: 'No such doctor request' },
    ]);
    expect(userUpdates).toEqual([{ id: 'u1', role: 'DOCTOR' }]);
    expect(requestUpdates).toHaveLength(1);
    expect(requestUpdates[0]).toMatchObject({ id: 'req1', status: 'approved' });
    expect(requestUpdates[0].reviewedAt).toBeDefined();
    expect(email.send).toHaveBeenCalledTimes(1);
    expect(email.send).toHaveBeenCalledWith(
      expect.objectContaining({ to: 'one@example.com' }),
    );
  });

  it('does not touch Postgres or email when nothing is eligible', async () => {
    const requests: Record<string, FakeRequest> = {
      req1: { status: 'rejected', userId: 'u1', user: { id: 'u1', email: 'one@example.com' } },
    };
    const { prisma, requestUpdates, userUpdates } = fakePrisma(requests);
    const email = fakeEmail();
    const service = new AdminService(prisma as any, email as any);

    const result = await service.bulkApprove(['req1']);

    expect(result.processed).toEqual([]);
    expect(result.skipped).toEqual([
      { id: 'req1', reason: 'Already rejected' },
    ]);
    expect(userUpdates).toEqual([]);
    expect(requestUpdates).toEqual([]);
    expect(email.send).not.toHaveBeenCalled();
  });

  it('skips a request whose user update fails, without marking it approved', async () => {
    const requests: Record<string, FakeRequest> = {
      req1: { status: 'pending', userId: 'u1', user: { id: 'u1', email: 'one@example.com' } },
    };
    const { prisma, requestUpdates } = fakePrisma(requests);
    prisma.user.update = jest.fn().mockRejectedValue(new Error('db down'));

    const service = new AdminService(prisma as any, fakeEmail() as any);
    const result = await service.bulkApprove(['req1']);

    expect(result.processed).toEqual([]);
    expect(result.skipped[0].id).toBe('req1');
    expect(requestUpdates).toEqual([]);
  });

  it('bulk-rejects pending requests with a reason, touching no user data', async () => {
    const requests: Record<string, FakeRequest> = {
      req1: { status: 'pending', userId: 'u1', user: { id: 'u1', email: 'one@example.com' } },
    };
    const { prisma, requestUpdates, userUpdates } = fakePrisma(requests);

    const service = new AdminService(prisma as any, fakeEmail() as any);
    const result = await service.bulkReject(['req1'], 'Missing license info');

    expect(result.processed).toEqual(['req1']);
    expect(userUpdates).toEqual([]);
    expect(requestUpdates).toHaveLength(1);
    expect(requestUpdates[0]).toMatchObject({
      id: 'req1',
      status: 'rejected',
      rejectionReason: 'Missing license info',
    });
    expect(requestUpdates[0].reviewedAt).toBeDefined();
  });
});
