import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AnswerQuestionDto } from './dto/answer-question.dto';
import { CreateQuestionDto } from './dto/create-question.dto';

// Ask-a-Doctor: a patient asks a specialty (not a specific doctor), and
// any doctor of that specialty can pick it up and answer it.
@Injectable()
export class QuestionsService {
  constructor(private readonly prisma: PrismaService) {}

  ask(patientId: string, dto: CreateQuestionDto) {
    return this.prisma.question.create({
      data: {
        patientId,
        specialty: dto.specialty,
        title: dto.title,
        description: dto.description,
        age: dto.age,
        gender: dto.gender,
        status: 'waiting',
      },
    });
  }

  listMine(patientId: string) {
    return this.prisma.question.findMany({
      where: { patientId },
      orderBy: { createdAt: 'desc' },
    });
  }

  // Once one doctor answers a question, it drops out of every *other*
  // same-specialty doctor's list entirely — it only keeps showing up for
  // the doctor who actually answered it (as their own answered history),
  // so nobody sees "your answer" on a question someone else answered.
  async listForDoctorUser(doctorUserId: string) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
    });
    if (!doctor) return [];

    const questions = await this.prisma.question.findMany({
      where: {
        specialty: doctor.specialty,
        OR: [{ status: { not: 'answered' } }, { answeredByDoctorId: doctor.id }],
      },
      orderBy: { createdAt: 'desc' },
      include: { patient: { select: { name: true } } },
    });
    return questions.map(({ patient, ...q }) => ({
      ...q,
      patientName: patient.name,
    }));
  }

  async answer(doctorUserId: string, questionId: string, dto: AnswerQuestionDto) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
      include: { user: true },
    });
    if (!doctor) throw new NotFoundException('No doctor profile yet');

    const question = await this.prisma.question.findUnique({
      where: { id: questionId },
    });
    if (!question) throw new NotFoundException('Question not found');
    if (question.status === 'answered') {
      throw new ConflictException('This question has already been answered');
    }

    // Stored at answer-time so the patient's question list doesn't need a
    // join just to show who answered.
    const doctorName = doctor.displayName || doctor.user.name;

    return this.prisma.question.update({
      where: { id: questionId },
      data: {
        answer: dto.answer,
        status: 'answered',
        answeredByDoctorId: doctor.id,
        doctorName,
        answeredAt: new Date(),
      },
    });
  }

  // Public profile data — a doctor's answered Q&A, shown on their
  // doctor-details page to any visitor, not just their own patients.
  listAnsweredForDoctor(doctorId: string) {
    return this.prisma.question.findMany({
      where: { answeredByDoctorId: doctorId, status: 'answered' },
      orderBy: { answeredAt: 'desc' },
    });
  }
}
