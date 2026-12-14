import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AnswerQuestionDto } from './dto/answer-question.dto';
import { CreateQuestionDto } from './dto/create-question.dto';
import { ListDoctorQuestionsDto } from './dto/list-doctor-questions.dto';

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
  // Real filter/sort/pagination (requirement 8): an explicit status
  // filter narrows within that same-specialty/own-answer rule, a
  // caller-chosen sort column, and skip/take with a total count.
  async listForDoctorUser(
    doctorUserId: string,
    query: ListDoctorQuestionsDto = {},
  ) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
    });
    if (!doctor) return { items: [], total: 0, page: 1, pageSize: 20 };

    const scope = {
      specialty: doctor.specialty,
      OR: [{ status: { not: 'answered' } }, { answeredByDoctorId: doctor.id }],
    };
    const where = query.status ? { ...scope, status: query.status } : scope;

    const page = query.page ?? 1;
    const pageSize = query.pageSize ?? 20;
    const sort = query.sort ?? 'createdAt';
    const order = query.order ?? 'desc';

    const [questions, total] = await this.prisma.$transaction([
      this.prisma.question.findMany({
        where,
        orderBy: { [sort]: order },
        skip: (page - 1) * pageSize,
        take: pageSize,
        include: { patient: { select: { name: true } } },
      }),
      this.prisma.question.count({ where }),
    ]);

    return {
      items: questions.map(({ patient, ...q }) => ({
        ...q,
        patientName: patient.name,
      })),
      total,
      page,
      pageSize,
    };
  }

  // The Delete in CRUD — the asking patient can withdraw their own
  // question (e.g. it was a mistake, or they got the answer elsewhere).
  async delete(patientId: string, questionId: string) {
    const question = await this.prisma.question.findUnique({
      where: { id: questionId },
    });
    if (!question) throw new NotFoundException('Question not found');
    if (question.patientId !== patientId) {
      throw new ForbiddenException('Not your question');
    }
    await this.prisma.question.delete({ where: { id: questionId } });
    return { id: questionId };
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
