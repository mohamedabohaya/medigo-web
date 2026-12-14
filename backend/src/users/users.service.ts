import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Gender } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  // Omits the password hash — this is what ends up on request.user for
  // every authenticated request (see JwtAuthGuard), so it must never carry
  // the hash back out through an endpoint like GET /users/me.
  findById(id: string) {
    return this.prisma.user.findUnique({
      where: { id },
      omit: { password: true },
    });
  }

  // Backs PATCH /users/me — a patient editing their own profile.
  updateSelf(
    userId: string,
    params: {
      name?: string;
      phone?: string;
      birthDate?: string;
      gender?: Gender;
    },
  ) {
    const { birthDate, ...rest } = params;
    return this.prisma.user.update({
      where: { id: userId },
      data: {
        ...rest,
        birthDate: birthDate ? new Date(birthDate) : undefined,
      },
    });
  }

  // The Delete in CRUD for a self-service account deletion. Same guard as
  // the admin's deleteUser: refuses when real history (appointments,
  // ratings, questions, a doctor application/profile) would otherwise be
  // orphaned or cascaded away.
  async deleteSelf(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        doctorProfile: {
          include: { _count: { select: { appointments: true, ratings: true } } },
        },
      },
    });
    if (!user) throw new NotFoundException('No such user');

    const [appointments, ratings, questions, doctorRequests] = await Promise.all([
      this.prisma.appointment.count({ where: { patientId: userId } }),
      this.prisma.rating.count({ where: { patientId: userId } }),
      this.prisma.question.count({ where: { patientId: userId } }),
      this.prisma.doctorRequest.count({ where: { userId } }),
    ]);
    const doctorAppointments = user.doctorProfile?._count.appointments ?? 0;
    const doctorRatings = user.doctorProfile?._count.ratings ?? 0;

    if (
      appointments ||
      ratings ||
      questions ||
      doctorRequests ||
      doctorAppointments ||
      doctorRatings
    ) {
      throw new ConflictException(
        'This account has existing appointments, ratings, questions, or a doctor application/profile — contact an admin to remove those first',
      );
    }

    if (user.doctorProfile) {
      await this.prisma.doctorProfile.delete({ where: { userId } });
    }
    await this.prisma.user.delete({ where: { id: userId } });
    return { id: userId };
  }
}
