import { computeAppointmentFee } from './fee-calculator';

describe('computeAppointmentFee', () => {
  it('adds a 10% platform fee on top of the consultation fee', () => {
    expect(computeAppointmentFee(100)).toEqual({
      consultationFee: 100,
      platformFee: 10,
      total: 110,
    });
  });

  it('rounds to 2 decimal places', () => {
    expect(computeAppointmentFee(33.333)).toEqual({
      consultationFee: 33.33,
      platformFee: 3.33,
      total: 36.66,
    });
  });

  it('handles a zero fee', () => {
    expect(computeAppointmentFee(0)).toEqual({
      consultationFee: 0,
      platformFee: 0,
      total: 0,
    });
  });

  it('rejects a negative consultation fee', () => {
    expect(() => computeAppointmentFee(-5)).toThrow(/cannot be negative/);
  });
});
