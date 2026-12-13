import { ConflictException } from '@nestjs/common';
import { DoctorRequestsService } from './doctor-requests.service';

type FakeDoc = { status: string; firebaseUid: string; createdAt: number };

// Same tiny Firestore stand-in approach as AdminService's spec — enough to
// drive the service's logic without a real Firestore/emulator.
function fakeFirestore(initialDocs: Record<string, FakeDoc> = {}) {
  const docs = { ...initialDocs };
  let counter = 0;
  const db = {
    collection: () => ({
      where: (field: string, _op: string, value: string) => ({
        limit: () => ({
          get: async () => ({
            empty: !Object.values(docs).some(
              (d) => (d as any)[field] === value,
            ),
            docs: Object.entries(docs)
              .filter(([, d]) => (d as any)[field] === value)
              .map(([id, d]) => ({
                id,
                data: () => ({
                  ...d,
                  createdAt: { toMillis: () => d.createdAt },
                }),
              })),
          }),
        }),
      }),
      add: async (data: Record<string, unknown>) => {
        const id = `new-${++counter}`;
        docs[id] = { ...(data as any), createdAt: Date.now() };
        return {
          id,
          get: async () => ({
            data: () => ({
              ...docs[id],
              createdAt: { toMillis: () => docs[id].createdAt },
            }),
          }),
        };
      },
    }),
  };
  return { firestore: { db } };
}

describe('DoctorRequestsService', () => {
  it('creates a new pending request when the applicant has none yet', async () => {
    const { firestore } = fakeFirestore();
    const service = new DoctorRequestsService(firestore as any);

    const result = await service.submit('uid-1', 'doc@example.com', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result).toMatchObject({
      firebaseUid: 'uid-1',
      email: 'doc@example.com',
      status: 'pending',
      name: 'Dr One',
    });
  });

  it('returns the existing request instead of duplicating it while still pending', async () => {
    const { firestore } = fakeFirestore({
      req1: { status: 'pending', firebaseUid: 'uid-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(firestore as any);

    const result = await service.submit('uid-1', 'doc@example.com', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result).toMatchObject({ id: 'req1', status: 'pending' });
  });

  it('rejects resubmission once already approved', async () => {
    const { firestore } = fakeFirestore({
      req1: { status: 'approved', firebaseUid: 'uid-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(firestore as any);

    await expect(
      service.submit('uid-1', 'doc@example.com', {
        name: 'Dr One',
        specialty: 'جلدية',
      } as any),
    ).rejects.toThrow(ConflictException);
  });

  it('allows a fresh application after a rejection', async () => {
    const { firestore } = fakeFirestore({
      req1: { status: 'rejected', firebaseUid: 'uid-1', createdAt: 100 },
    });
    const service = new DoctorRequestsService(firestore as any);

    const result = await service.submit('uid-1', 'doc@example.com', {
      name: 'Dr One',
      specialty: 'جلدية',
    } as any);

    expect(result.id).not.toBe('req1');
    expect(result).toMatchObject({ status: 'pending' });
  });

  it('findLatestForUid returns null when the applicant has no request', async () => {
    const { firestore } = fakeFirestore();
    const service = new DoctorRequestsService(firestore as any);

    expect(await service.findLatestForUid('uid-none')).toBeNull();
  });

  it('findLatestForUid returns the most recently created request', async () => {
    const { firestore } = fakeFirestore({
      older: { status: 'rejected', firebaseUid: 'uid-1', createdAt: 100 },
      newer: { status: 'pending', firebaseUid: 'uid-1', createdAt: 200 },
    });
    const service = new DoctorRequestsService(firestore as any);

    const result = await service.findLatestForUid('uid-1');
    expect(result?.id).toBe('newer');
  });
});
