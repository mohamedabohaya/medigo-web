import { Injectable, Logger } from '@nestjs/common';
import { Role } from '@prisma/client';
import { FieldValue } from 'firebase-admin/firestore';
import { FirestoreService } from '../firebase/firestore.service';
import { PrismaService } from '../prisma/prisma.service';
import { EmailService } from '../notifications/email.service';

const DOCTOR_REQUESTS_COLLECTION = 'doctorRequests';

// Shape of a document in Firestore's doctorRequests collection — this is
// the one flexible/variable-shape collection per the proposed database
// design; it lives in Firestore, not Postgres, because it's a one-off
// application form, not a relational, queried-often business entity.
interface DoctorRequestDoc {
  firebaseUid: string;
  name: string;
  phone?: string;
  email?: string;
  specialty?: string;
  status: 'pending' | 'approved' | 'rejected';
}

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
    private readonly firestore: FirestoreService,
    private readonly prisma: PrismaService,
    private readonly email: EmailService,
  ) {}

  async listPendingDoctorRequests() {
    const snapshot = await this.firestore.db
      .collection(DOCTOR_REQUESTS_COLLECTION)
      .where('status', '==', 'pending')
      .limit(50)
      .get();

    return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
  }

  async bulkApprove(requestIds: string[]): Promise<BulkActionResult> {
    const { toProcess, skipped } = await this.loadPendingRequests(requestIds);

    // Postgres side first, one request at a time: if a user upsert fails,
    // that id is skipped and never reaches the Firestore batch below, so
    // its request document stays "pending" rather than getting marked
    // approved with no matching user.
    const approved: { id: string; data: DoctorRequestDoc }[] = [];
    for (const request of toProcess) {
      try {
        await this.prisma.user.upsert({
          where: { firebaseUid: request.data.firebaseUid },
          update: { role: Role.DOCTOR },
          create: {
            firebaseUid: request.data.firebaseUid,
            role: Role.DOCTOR,
            name: request.data.name,
            phone: request.data.phone,
            email: request.data.email,
          },
        });
        approved.push(request);
      } catch (err) {
        this.logger.error(
          `Failed to upsert user for request ${request.id}`,
          err as Error,
        );
        skipped.push({
          id: request.id,
          reason: 'Could not create/update the matching user record',
        });
      }
    }

    if (approved.length > 0) {
      const batch = this.firestore.db.batch();
      for (const { id } of approved) {
        batch.update(
          this.firestore.db.collection(DOCTOR_REQUESTS_COLLECTION).doc(id),
          { status: 'approved', reviewedAt: FieldValue.serverTimestamp() },
        );
      }
      await batch.commit();

      for (const { data } of approved) {
        await this.email.send({
          to: data.email ?? '',
          subject: 'Your MediGo doctor application was approved',
          html: '<p>You can now complete your clinic profile and start accepting bookings.</p>',
        });
      }
    }

    return { processed: approved.map((r) => r.id), skipped };
  }

  async bulkReject(
    requestIds: string[],
    reason?: string,
  ): Promise<BulkActionResult> {
    const { toProcess, skipped } = await this.loadPendingRequests(requestIds);

    if (toProcess.length > 0) {
      const batch = this.firestore.db.batch();
      for (const { id } of toProcess) {
        batch.update(
          this.firestore.db.collection(DOCTOR_REQUESTS_COLLECTION).doc(id),
          {
            status: 'rejected',
            rejectionReason: reason ?? null,
            reviewedAt: FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }

    return { processed: toProcess.map((r) => r.id), skipped };
  }

  private async loadPendingRequests(requestIds: string[]) {
    const refs = requestIds.map((id) =>
      this.firestore.db.collection(DOCTOR_REQUESTS_COLLECTION).doc(id),
    );
    const snapshots = await this.firestore.db.getAll(...refs);

    const toProcess: { id: string; data: DoctorRequestDoc }[] = [];
    const skipped: { id: string; reason: string }[] = [];

    snapshots.forEach((snap, i) => {
      const id = requestIds[i];
      if (!snap.exists) {
        skipped.push({ id, reason: 'No such doctor request' });
        return;
      }
      const data = snap.data() as DoctorRequestDoc;
      if (data.status !== 'pending') {
        skipped.push({ id, reason: `Already ${data.status}` });
        return;
      }
      toProcess.push({ id, data });
    });

    return { toProcess, skipped };
  }
}
