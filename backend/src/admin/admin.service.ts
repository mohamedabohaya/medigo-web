import { Injectable, Logger } from '@nestjs/common';
import { Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { EmailService } from '../notifications/email.service';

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

  listPendingDoctorRequests() {
    return this.prisma.doctorRequest.findMany({
      where: { status: 'pending' },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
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
