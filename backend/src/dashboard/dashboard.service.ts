import { Injectable, NotFoundException } from '@nestjs/common';
import { AppointmentStatus, Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { FirestoreService } from '../firebase/firestore.service';

const DOCTOR_REQUESTS_COLLECTION = 'doctorRequests';

// The spec's "dashboard with meaningful indicators, summaries, or charts
// derived from application data" — real aggregate queries, not a
// hardcoded/static list like the original app's dashboard tabs.
@Injectable()
export class DashboardService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly firestore: FirestoreService,
  ) {}

  async forDoctor(userId: string) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId },
    });
    if (!doctor) throw new NotFoundException('No doctor profile yet');

    const [statusCounts, earnings] = await Promise.all([
      this.prisma.appointment.groupBy({
        by: ['status'],
        where: { doctorId: doctor.id },
        _count: true,
      }),
      this.prisma.transaction.aggregate({
        where: { appointment: { doctorId: doctor.id } },
        _sum: { total: true },
      }),
    ]);

    return {
      appointmentsByStatus: Object.fromEntries(
        Object.values(AppointmentStatus).map((status) => [
          status,
          statusCounts.find((c) => c.status === status)?._count ?? 0,
        ]),
      ),
      totalEarnings: earnings._sum.total ?? 0,
      ratingAvg: doctor.ratingAvg,
      ratingCount: doctor.ratingCount,
    };
  }

  async forAdmin() {
    const [
      totalPatients,
      totalDoctors,
      totalAppointments,
      revenue,
      pendingRequests,
    ] = await Promise.all([
      this.prisma.user.count({ where: { role: Role.PATIENT } }),
      this.prisma.user.count({ where: { role: Role.DOCTOR } }),
      this.prisma.appointment.count(),
      this.prisma.transaction.aggregate({ _sum: { total: true } }),
      this.firestore.db
        .collection(DOCTOR_REQUESTS_COLLECTION)
        .where('status', '==', 'pending')
        .count()
        .get(),
    ]);

    return {
      totalPatients,
      totalDoctors,
      totalAppointments,
      totalRevenue: revenue._sum.total ?? 0,
      pendingDoctorRequests: pendingRequests.data().count,
    };
  }
}
