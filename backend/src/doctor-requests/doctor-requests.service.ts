import { ConflictException, Injectable } from '@nestjs/common';
import { FieldValue } from 'firebase-admin/firestore';
import { FirestoreService } from '../firebase/firestore.service';
import { SubmitDoctorRequestDto } from './dto/submit-doctor-request.dto';

const DOCTOR_REQUESTS_COLLECTION = 'doctorRequests';

// The applicant-facing half of the doctor-application flow — AdminModule
// is the reviewer-facing half (list/bulk-approve/bulk-reject). Lives in
// Firestore, not Postgres: a one-off application form, not relational,
// queried-often business data. A real Postgres User row only exists once
// an admin approves it (see AdminService.bulkApprove).
@Injectable()
export class DoctorRequestsService {
  constructor(private readonly firestore: FirestoreService) {}

  // No orderBy here on purpose — a `where` + `orderBy` on different fields
  // needs a Firestore composite index (see QuestionsService), and one
  // applicant has at most a handful of requests (resubmission after a
  // rejection), so sorting the few results in memory avoids that entirely.
  async findLatestForUid(firebaseUid: string) {
    const snapshot = await this.firestore.db
      .collection(DOCTOR_REQUESTS_COLLECTION)
      .where('firebaseUid', '==', firebaseUid)
      .limit(10)
      .get();
    if (snapshot.empty) return null;

    const docs = snapshot.docs
      .map((d) => ({ id: d.id, ...d.data() }) as any)
      .sort(
        (a, b) =>
          (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0),
      );
    return docs[0];
  }

  async submit(
    firebaseUid: string,
    email: string | undefined,
    dto: SubmitDoctorRequestDto,
  ) {
    const existing = await this.findLatestForUid(firebaseUid);
    if (existing) {
      if (existing.status === 'pending') return existing;
      if (existing.status === 'approved') {
        throw new ConflictException(
          'This account is already an approved doctor — sign in instead',
        );
      }
      // Rejected — fall through and let them submit a fresh application.
    }

    const ref = await this.firestore.db
      .collection(DOCTOR_REQUESTS_COLLECTION)
      .add({
        ...dto,
        firebaseUid,
        email: email ?? null,
        status: 'pending',
        createdAt: FieldValue.serverTimestamp(),
      });
    const snap = await ref.get();
    return { id: ref.id, ...snap.data() };
  }
}
