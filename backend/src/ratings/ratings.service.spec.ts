import { AppointmentStatus } from '@prisma/client';
import { RatingsService } from './ratings.service';

function makeService(appointment: any) {
  const tx = {
    rating: {
      create: jest.fn().mockResolvedValue({}),
      aggregate: jest
        .fn()
        .mockResolvedValue({ _avg: { score: 4.5 }, _count: 2 }),
    },
    doctorProfile: {
      update: jest.fn().mockResolvedValue({ ratingAvg: 4.5, ratingCount: 2 }),
    },
  };
  const prisma = {
    appointment: { findUnique: jest.fn().mockResolvedValue(appointment) },
    $transaction: jest.fn((cb: (tx: unknown) => unknown) => cb(tx)),
  };
  return { service: new RatingsService(prisma as any), prisma, tx };
}

describe('RatingsService.rate', () => {
  const baseAppointment = {
    id: 'appt-1',
    patientId: 'patient-1',
    doctorId: 'doctor-1',
    status: AppointmentStatus.DONE,
    rating: null,
  };

  it('creates a rating and recomputes the doctor average from all ratings', async () => {
    const { service, tx } = makeService(baseAppointment);

    const result = await service.rate('patient-1', {
      appointmentId: 'appt-1',
      score: 5,
    });

    expect(tx.rating.create).toHaveBeenCalledWith({
      data: {
        appointmentId: 'appt-1',
        patientId: 'patient-1',
        doctorId: 'doctor-1',
        score: 5,
        comment: undefined,
      },
    });
    expect(tx.doctorProfile.update).toHaveBeenCalledWith({
      where: { id: 'doctor-1' },
      data: { ratingAvg: 4.5, ratingCount: 2 },
    });
    expect(result).toEqual({ ratingAvg: 4.5, ratingCount: 2 });
  });

  it("rejects rating someone else's appointment", async () => {
    const { service } = makeService(baseAppointment);
    await expect(
      service.rate('someone-else', { appointmentId: 'appt-1', score: 5 }),
    ).rejects.toThrow('Not your appointment');
  });

  it('rejects rating an appointment that is not done yet', async () => {
    const { service } = makeService({
      ...baseAppointment,
      status: AppointmentStatus.PENDING,
    });
    await expect(
      service.rate('patient-1', { appointmentId: 'appt-1', score: 5 }),
    ).rejects.toThrow('Can only rate a completed appointment');
  });

  it('rejects rating the same appointment twice', async () => {
    const { service } = makeService({
      ...baseAppointment,
      rating: { id: 'existing' },
    });
    await expect(
      service.rate('patient-1', { appointmentId: 'appt-1', score: 5 }),
    ).rejects.toThrow('already been rated');
  });
});
