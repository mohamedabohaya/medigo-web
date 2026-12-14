import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { FieldValue } from 'firebase-admin/firestore';
import { FirestoreService } from '../firebase/firestore.service';
import { PrismaService } from '../prisma/prisma.service';
import { AnswerQuestionDto } from './dto/answer-question.dto';
import { CreateQuestionDto } from './dto/create-question.dto';

const QUESTIONS_COLLECTION = 'questions';

// Ask-a-Doctor lives entirely in Firestore, per the proposed database
// design: a one-off Q&A thread is variable-shape, written once and mostly
// read back whole — exactly what doesn't need a relational schema.
@Injectable()
export class QuestionsService {
  constructor(
    private readonly firestore: FirestoreService,
    private readonly prisma: PrismaService,
  ) {}

  async ask(patientId: string, patientName: string, dto: CreateQuestionDto) {
    const doc = await this.firestore.db.collection(QUESTIONS_COLLECTION).add({
      patientId,
      patientName,
      specialty: dto.specialty,
      title: dto.title,
      description: dto.description,
      age: dto.age ?? null,
      gender: dto.gender ?? null,
      answer: null,
      status: 'open',
      createdAt: FieldValue.serverTimestamp(),
    });
    const snap = await doc.get();
    return { id: doc.id, ...snap.data() };
  }

  async listMine(patientId: string) {
    const snapshot = await this.firestore.db
      .collection(QUESTIONS_COLLECTION)
      .where('patientId', '==', patientId)
      .orderBy('createdAt', 'desc')
      .get();
    const items = snapshot.docs.map((d) => ({ id: d.id, ...d.data() }) as any);
    return this.withDoctorNames(items);
  }

  // Answered questions written before doctorName started being stored at
  // answer-time (or any that otherwise lost it) only have
  // answeredByDoctorId — resolve those here instead of leaving them stuck
  // showing no doctor name forever.
  private async withDoctorNames(items: any[]) {
    const missingIds = [
      ...new Set(
        items
          .filter((q) => q.status === 'answered' && !q.doctorName && q.answeredByDoctorId)
          .map((q) => q.answeredByDoctorId as string),
      ),
    ];
    if (missingIds.length === 0) return items;

    const doctors = await this.prisma.doctorProfile.findMany({
      where: { id: { in: missingIds } },
      include: { user: true },
    });
    const nameById = new Map(
      doctors.map((d) => [d.id, d.displayName || d.user.name]),
    );
    return items.map((q) =>
      q.status === 'answered' && !q.doctorName && q.answeredByDoctorId
        ? { ...q, doctorName: nameById.get(q.answeredByDoctorId) ?? q.doctorName }
        : q,
    );
  }

  // Any doctor of the matching specialty can pick up and answer a
  // question — patients ask a specialty, not a specific doctor (mirrors
  // the original app's model). Once one of them answers it, it drops out
  // of every *other* same-specialty doctor's list entirely — it only
  // keeps showing up for the doctor who actually answered it (as their
  // own answered history), so nobody sees "your answer" on a question
  // someone else answered.
  async listForDoctorUser(doctorUserId: string) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
    });
    if (!doctor) return [];

    const snapshot = await this.firestore.db
      .collection(QUESTIONS_COLLECTION)
      .where('specialty', '==', doctor.specialty)
      .orderBy('createdAt', 'desc')
      .get();
    return snapshot.docs
      .map((d) => ({ id: d.id, ...d.data() }))
      .filter(
        (q: any) => q.status !== 'answered' || q.answeredByDoctorId === doctor.id,
      );
  }

  async answer(
    doctorUserId: string,
    questionId: string,
    dto: AnswerQuestionDto,
  ) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
      include: { user: true },
    });
    if (!doctor) throw new NotFoundException('No doctor profile yet');

    const ref = this.firestore.db
      .collection(QUESTIONS_COLLECTION)
      .doc(questionId);
    const snap = await ref.get();
    if (!snap.exists) throw new NotFoundException('Question not found');
    if (snap.data()?.status === 'answered') {
      throw new ConflictException('This question has already been answered');
    }

    // Stored at answer-time (like patientName is at ask-time) so the
    // patient's question list doesn't need a Postgres join just to show
    // who answered.
    const doctorName = doctor.displayName || doctor.user.name;

    await ref.update({
      answer: dto.answer,
      status: 'answered',
      answeredByDoctorId: doctor.id,
      doctorName,
      answeredAt: FieldValue.serverTimestamp(),
    });
    const updated = await ref.get();
    return { id: ref.id, ...updated.data() };
  }
}
