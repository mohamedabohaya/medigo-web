import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AppointmentStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateRatingDto } from './dto/create-rating.dto';

@Injectable()
export class RatingsService {
  constructor(private readonly prisma: PrismaService) {}

  // Mirrors the original app's addAppointmentRating: one rating per
  // completed appointment, and the doctor's running average/count are
  // recomputed from the Rating table rather than incremented by hand, so
  // they can never drift out of sync with it.
  async rate(patientId: string, dto: CreateRatingDto) {
    const appointment = await this.prisma.appointment.findUnique({
      where: { id: dto.appointmentId },
      include: { rating: true },
    });
    if (!appointment) throw new NotFoundException('Appointment not found');
    if (appointment.patientId !== patientId) {
      throw new ForbiddenException('Not your appointment');
    }
    if (appointment.status !== AppointmentStatus.DONE) {
      throw new BadRequestException('Can only rate a completed appointment');
    }
    if (appointment.rating) {
      throw new ConflictException('This appointment has already been rated');
    }

    const doctorId = appointment.doctorId;

    return this.prisma.$transaction(async (tx) => {
      await tx.rating.create({
        data: {
          appointmentId: appointment.id,
          patientId,
          doctorId,
          score: dto.score,
          comment: dto.comment,
        },
      });

      const aggregate = await tx.rating.aggregate({
        where: { doctorId },
        _avg: { score: true },
        _count: true,
      });

      return tx.doctorProfile.update({
        where: { id: doctorId },
        data: {
          ratingAvg: aggregate._avg.score ?? 0,
          ratingCount: aggregate._count,
        },
      });
    });
  }
}
