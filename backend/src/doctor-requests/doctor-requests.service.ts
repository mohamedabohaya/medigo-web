import { ConflictException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { SubmitDoctorRequestDto } from './dto/submit-doctor-request.dto';

// The applicant-facing half of the doctor-application flow — AdminModule
// is the reviewer-facing half (list/bulk-approve/bulk-reject).
@Injectable()
export class DoctorRequestsService {
  constructor(private readonly prisma: PrismaService) {}

  findLatestForUser(userId: string) {
    return this.prisma.doctorRequest.findFirst({
      where: { userId },
      orderBy: { createdAt: 'desc' },
    });
  }

  async submit(userId: string, dto: SubmitDoctorRequestDto) {
    const existing = await this.findLatestForUser(userId);
    if (existing) {
      if (existing.status === 'pending') return existing;
      if (existing.status === 'approved') {
        throw new ConflictException(
          'This account is already an approved doctor — sign in instead',
        );
      }
      // Rejected — fall through and let them submit a fresh application.
    }

    return this.prisma.doctorRequest.create({
      data: { ...dto, userId, status: 'pending' },
    });
  }
}
