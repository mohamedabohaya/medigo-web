import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AppointmentStatus, DoctorProfile, Role, ServiceType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { EmailService } from '../notifications/email.service';
import { CreateAppointmentDto } from './dto/create-appointment.dto';
import { ListAppointmentsDto } from './dto/list-appointments.dto';
import { computeAppointmentFee } from './fee-calculator';

@Injectable()
export class AppointmentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly email: EmailService,
  ) {}

  // Booking + the computed-fee business process in one step: the
  // Transaction row is the stored output the spec's item 7 asks for.
  async book(patientId: string, dto: CreateAppointmentDto) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { id: dto.doctorId },
    });
    if (!doctor) throw new NotFoundException('Doctor not found');

    const fee = computeAppointmentFee(
      this.priceFor(doctor, dto.serviceType),
    );

    const appointment = await this.prisma.appointment.create({
      data: {
        patientId,
        doctorId: dto.doctorId,
        serviceType: dto.serviceType,
        scheduledAt: new Date(dto.scheduledAt),
        addressCity: dto.addressCity,
        addressArea: dto.addressArea,
        addressStreet: dto.addressStreet,
        addressBuilding: dto.addressBuilding,
        addressFloor: dto.addressFloor,
        addressApartment: dto.addressApartment,
        addressLandmark: dto.addressLandmark,
        callType: dto.callType,
        symptoms: dto.symptoms,
        patientAge: dto.patientAge,
        patientGender: dto.patientGender,
        patientPhone: dto.patientPhone,
        paymentAttachment: dto.paymentAttachment,
        paymentAttachmentType: dto.paymentAttachmentType,
        transaction: { create: fee },
      },
      include: {
        transaction: true,
        patient: {
          select: {
            id: true,
            name: true,
            email: true,
            phone: true,
            birthDate: true,
            gender: true,
          },
        },
      },
    });

    // Fire-and-forget-ish, but awaited so failures are logged by
    // EmailService rather than lost — a notification failure must never
    // undo or fail the booking itself.
    await this.email.send({
      to: appointment.patient.email ?? '',
      subject: 'MediGo booking confirmed',
      html: `<p>Your appointment on ${appointment.scheduledAt.toDateString()} is confirmed. Total: ${fee.total}.</p>`,
    });

    return appointment;
  }

  // Each service type now has its own price (see prisma/schema.prisma);
  // home-visit/phone-consult fall back to the clinic-visit price when a
  // doctor hasn't set one of their own yet.
  private priceFor(doctor: DoctorProfile, serviceType: ServiceType): number {
    if (serviceType === 'HOME_VISIT' && doctor.priceHomeVisit != null) {
      return Number(doctor.priceHomeVisit);
    }
    if (serviceType === 'PHONE_CONSULT' && doctor.pricePhoneConsult != null) {
      return Number(doctor.pricePhoneConsult);
    }
    return Number(doctor.price);
  }

  async listForPatient(patientId: string, query: ListAppointmentsDto) {
    return this.paginate({ patientId }, query);
  }

  async listForDoctorUser(doctorUserId: string, query: ListAppointmentsDto) {
    const doctor = await this.prisma.doctorProfile.findUnique({
      where: { userId: doctorUserId },
    });
    if (!doctor)
      return {
        items: [],
        total: 0,
        page: query.page,
        pageSize: query.pageSize,
      };
    return this.paginate({ doctorId: doctor.id }, query);
  }

  // Either the patient or the treating doctor may cancel.
  async cancel(userId: string, role: Role, appointmentId: string) {
    const appointment = await this.prisma.appointment.findUnique({
      where: { id: appointmentId },
      include: { doctor: true },
    });
    if (!appointment) throw new NotFoundException('Appointment not found');

    const owns =
      (role === Role.PATIENT && appointment.patientId === userId) ||
      (role === Role.DOCTOR && appointment.doctor.userId === userId);
    if (!owns) throw new ForbiddenException('Not your appointment');

    return this.prisma.appointment.update({
      where: { id: appointmentId },
      data: { status: AppointmentStatus.CANCELLED },
    });
  }

  async markDone(doctorUserId: string, appointmentId: string) {
    const appointment = await this.prisma.appointment.findUnique({
      where: { id: appointmentId },
      include: { doctor: true },
    });
    if (!appointment) throw new NotFoundException('Appointment not found');
    if (appointment.doctor.userId !== doctorUserId) {
      throw new ForbiddenException('Not your appointment');
    }
    return this.prisma.appointment.update({
      where: { id: appointmentId },
      data: { status: AppointmentStatus.DONE },
    });
  }

  // The Delete in CRUD — an admin hard-deleting an appointment (e.g. test
  // data, or a duplicate). Its own Transaction/Rating rows have no other
  // owner, so they're removed first in the same transaction; nothing else
  // in the schema references an Appointment's id.
  async remove(id: string) {
    const appointment = await this.prisma.appointment.findUnique({
      where: { id },
    });
    if (!appointment) throw new NotFoundException('Appointment not found');

    await this.prisma.$transaction([
      this.prisma.rating.deleteMany({ where: { appointmentId: id } }),
      this.prisma.transaction.deleteMany({ where: { appointmentId: id } }),
      this.prisma.appointment.delete({ where: { id } }),
    ]);
    return { id };
  }

  private async paginate(
    where: { patientId?: string; doctorId?: string },
    query: ListAppointmentsDto,
  ) {
    const page = query.page ?? 1;
    const pageSize = query.pageSize ?? 10;
    const fullWhere = query.status ? { ...where, status: query.status } : where;

    const [items, total] = await this.prisma.$transaction([
      this.prisma.appointment.findMany({
        where: fullWhere,
        orderBy: { [query.sort ?? 'scheduledAt']: query.order ?? 'desc' },
        skip: (page - 1) * pageSize,
        take: pageSize,
        include: {
          transaction: true,
          patient: {
            select: { name: true, phone: true, birthDate: true, gender: true },
          },
          doctor: { include: { user: { select: { name: true } } } },
          rating: true,
        },
      }),
      this.prisma.appointment.count({ where: fullWhere }),
    ]);

    return { items, total, page, pageSize };
  }
}
