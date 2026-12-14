import { ConflictException } from '@nestjs/common';
import { DoctorRequestsService } from './doctor-requests.service';

type FakeDoctorRequest = { status: string; userId: string; createdAt: number };

// A tiny stand-in for PrismaService — enough to drive the service's logic
// without a real database.
function fakePrisma(initial: Record<string, FakeDoctorRequest> = {}) {
  const requests = { ...initial };
  let counter = 0;
  const prisma = {
    doctorRequest: {
      findFirst: async ({ where, orderBy }: any) => {
        const matches = Object.entries(requests)
          .filter(([, r]) => r.userId === where.userId)
          .sort((a, b) =>
            orderBy.createdAt === 'desc'
              ? b[1].createdAt - a[1].createdAt
              : a[1].createdAt - b[1].createdAt,
          );
        if (matches.length === 0) return null;
        const [id, data] = matches[0];
        return { id, ...data };
      },
      create: async ({ data }: any) => {
        const id = `new-${++counter}`;
        requests[id] = { ...data, createdAt: Date.now() };
        return { id, ...requests[id] };
      },
    },
  };
  return { prisma };
}

describe('DoctorRequestsService', () => {
  it('creates a new pending request when the applicant has none yet', async () => {
    const { prisma } = fakePrisma();
    const service = new DoctorRequestsService(prisma as any);

    const result = await service.submit('user-1', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result).toMatchObject({
      userId: 'user-1',
      status: 'pending',
      name: 'Dr One',
    });
  });

  it('returns the existing request instead of duplicating it while still pending', async () => {
    const { prisma } = fakePrisma({
      req1: { status: 'pending', userId: 'user-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(prisma as any);

    const result = await service.submit('user-1', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result).toMatchObject({ id: 'req1', status: 'pending' });
  });

  it('rejects resubmission once already approved', async () => {
    const { prisma } = fakePrisma({
      req1: { status: 'approved', userId: 'user-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(prisma as any);

    await expect(
      service.submit('user-1', {
        name: 'Dr One',
        specialty: 'جلدية',
      } as any),
    ).rejects.toThrow(ConflictException);
  });

  it('allows a fresh application after a rejection', async () => {
    const { prisma } = fakePrisma({
      req1: { status: 'rejected', userId: 'user-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(prisma as any);

    const result = await service.submit('user-1', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result.id).not.toBe('req1');
    expect(result).toMatchObject({ status: 'pending' });
  });

  it('findLatestForUser returns null when the applicant has no request', async () => {
    const { prisma } = fakePrisma();
    const service = new DoctorRequestsService(prisma as any);

    expect(await service.findLatestForUser('user-none')).toBeNull();
  });

  it('findLatestForUser returns the most recently created request', async () => {
    const { prisma } = fakePrisma({
      older: { status: 'rejected', userId: 'user-1', createdAt: 100 },
      newer: { status: 'pending', userId: 'user-1', createdAt: 200 },
    });
    const service = new DoctorRequestsService(prisma as any);

    const result = await service.findLatestForUser('user-1');
    expect(result?.id).toBe('newer');
  });
});
