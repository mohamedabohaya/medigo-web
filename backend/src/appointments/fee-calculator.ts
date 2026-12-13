// The "meaningful business process involving computation" the spec asks
// for: a booking's consultation fee plus a platform fee, computed once at
// booking time and stored as a Transaction row (see AppointmentsService).
// Kept as a plain function so it's trivial to unit-test on its own.
export const PLATFORM_FEE_RATE = 0.1; // 10%

export interface FeeBreakdown {
  consultationFee: number;
  platformFee: number;
  total: number;
}

export function computeAppointmentFee(consultationFee: number): FeeBreakdown {
  if (consultationFee < 0) {
    throw new Error('consultationFee cannot be negative');
  }
  const platformFee = round2(consultationFee * PLATFORM_FEE_RATE);
  const total = round2(consultationFee + platformFee);
  return { consultationFee: round2(consultationFee), platformFee, total };
}

function round2(value: number): number {
  return Math.round(value * 100) / 100;
}
