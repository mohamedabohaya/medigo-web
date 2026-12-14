import {
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { EmailService } from '../notifications/email.service';
import { ListDoctorRequestsDto } from './dto/list-doctor-requests.dto';
import { ListUsersDto } from './dto/list-users.dto';

export interface BulkActionResult {
  processed: string[];
  skipped: { id: string; reason: string }[];
}

// This is the piece the original app never actually had (see the analysis
// doc's compliance matrix: "no admin screen, no real approval flow").
// Approving/rejecting here is a real server-side action, not a UI button
// that fakes a decision.
@Injectable()
export class AdminService {
  private readonly logger = new Logger('AdminService');

  constructor(
    private readonly prisma: PrismaService,
    private readonly email: EmailService,
  ) {}

  // GET /admin/doctor-requests — real search/filter/sort/pagination over
  // Prisma, not a hardcoded top-50 (the gap flagged in the compliance
  // review): status filter, free-text match on name/specialty, a
  // caller-chosen sort column, and skip/take with a total count.
  async listDoctorRequests(query: ListDoctorRequestsDto) {
    const where: Prisma.DoctorRequestWhereInput = {};
    if (query.status) {
      where.status = query.status;
    }
    if (query.q) {
      where.OR = [
        { name: { contains: query.q, mode: 'insensitive' } },
        { specialty: { contains: query.q, mode: 'insensitive' } },
      ];
    }

    const page = query.page ?? 1;
    const pageSize = query.pageSize ?? 20;
    const sort = query.sort ?? 'createdAt';
    const order = query.order ?? 'desc';

    const [items, total] = await this.prisma.$transaction([
      this.prisma.doctorRequest.findMany({
        where,
        orderBy: { [sort]: order },
        skip: (page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.doctorRequest.count({ where }),
    ]);

    return { items, total, page, pageSize };
  }

  async deleteDoctorRequest(id: string) {
    const request = await this.prisma.doctorRequest.findUnique({
      where: { id },
    });
    if (!request) throw new NotFoundException('No such doctor request');
    await this.prisma.doctorRequest.delete({ where: { id } });
    return { id };
  }

  // GET /admin/users — real search/filter/sort/pagination (requirement 8)
  // over the one User table every role shares.
  async listUsers(query: ListUsersDto) {
    const where: Prisma.UserWhereInput = {};
    if (query.role) where.role = query.role;
    if (query.q) {
      where.OR = [
        { name: { contains: query.q, mode: 'insensitive' } },
        { email: { contains: query.q, mode: 'insensitive' } },
        { phone: { contains: query.q, mode: 'insensitive' } },
      ];
    }

    const page = query.page ?? 1;
    const pageSize = query.pageSize ?? 20;
    const sort = query.sort ?? 'createdAt';
    const order = query.order ?? 'desc';

    const [items, total] = await this.prisma.$transaction([
      this.prisma.user.findMany({
        where,
        orderBy: { [sort]: order },
        skip: (page - 1) * pageSize,
        take: pageSize,
        omit: { password: true },
      }),
      this.prisma.user.count({ where }),
    ]);

    return { items, total, page, pageSize };
  }

  // The Delete in CRUD for the User entity. Refuses (409, not a crash) when
  // the account has real history attached — an appointment, a rating, a
  // question, a doctor application, or a completed doctor profile — so
  // deleting one person's account can never silently destroy another
  // person's booking/rating/history by cascade.
  async deleteUser(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id },
      include: {
        doctorProfile: { include: { _count: { select: { appointments: true, ratings: true } } } },
      },
    });
    if (!user) throw new NotFoundException('No such user');

    const [appointments, ratings, questions, doctorRequests] = await Promise.all([
      this.prisma.appointment.count({ where: { patientId: id } }),
      this.prisma.rating.count({ where: { patientId: id } }),
      this.prisma.question.count({ where: { patientId: id } }),
      this.prisma.doctorRequest.count({ where: { userId: id } }),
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
        'This account has existing appointments, ratings, questions, or a doctor application/profile — remove those first',
      );
    }

    if (user.doctorProfile) {
      await this.prisma.doctorProfile.delete({ where: { userId: id } });
    }
    await this.prisma.user.delete({ where: { id } });
    return { id };
  }

  async bulkApprove(requestIds: string[]): Promise<BulkActionResult> {
    const { toProcess, skipped } = await this.loadPendingRequests(requestIds);

    const approved: (typeof toProcess)[number][] = [];
    for (const request of toProcess) {
      try {
        // One transaction per request: if the user-role update fails, the
        // request stays "pending" rather than getting marked approved
        // with no matching role change. The callback form, not the array
        // form, so neither query runs until the transaction actually
        // starts.
        await this.prisma.$transaction(async (tx) => {
          await tx.doctorRequest.update({
            where: { id: request.id },
            data: { status: 'approved', reviewedAt: new Date() },
          });
          await tx.user.update({
            where: { id: request.userId },
            data: { role: Role.DOCTOR },
          });
        });
        approved.push(request);
      } catch (err) {
        this.logger.error(
          `Failed to approve request ${request.id}`,
          err as Error,
        );
        skipped.push({
          id: request.id,
          reason: 'Could not update the matching user record',
        });
      }
    }

    for (const request of approved) {
      await this.email.send({
        to: request.user.email ?? '',
        subject: 'Your MediGo doctor application was approved',
        html: '<p>You can now complete your clinic profile and start accepting bookings.</p>',
      });
    }

    return { processed: approved.map((r) => r.id), skipped };
  }

  async bulkReject(
    requestIds: string[],
    reason?: string,
  ): Promise<BulkActionResult> {
    const { toProcess, skipped } = await this.loadPendingRequests(requestIds);

    if (toProcess.length > 0) {
      await this.prisma.doctorRequest.updateMany({
        where: { id: { in: toProcess.map((r) => r.id) } },
        data: {
          status: 'rejected',
          rejectionReason: reason ?? null,
          reviewedAt: new Date(),
        },
      });
    }

    return { processed: toProcess.map((r) => r.id), skipped };
  }

  private async loadPendingRequests(requestIds: string[]) {
    const requests = await this.prisma.doctorRequest.findMany({
      where: { id: { in: requestIds } },
      include: { user: true },
    });
    const byId = new Map(requests.map((r) => [r.id, r]));

    const toProcess: (typeof requests)[number][] = [];
    const skipped: { id: string; reason: string }[] = [];

    for (const id of requestIds) {
      const request = byId.get(id);
      if (!request) {
        skipped.push({ id, reason: 'No such doctor request' });
        continue;
      }
      if (request.status !== 'pending') {
        skipped.push({ id, reason: `Already ${request.status}` });
        continue;
      }
      toProcess.push(request);
    }

    return { toProcess, skipped };
  }
}
