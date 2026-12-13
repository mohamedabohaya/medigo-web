import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateDoctorProfileDto } from './dto/create-doctor-profile.dto';
import { SearchDoctorsDto } from './dto/search-doctors.dto';
import { UpdateDoctorProfileDto } from './dto/update-doctor-profile.dto';

const SERVICE_TYPE_FIELD = {
  clinic: 'offersClinicVisit',
  home: 'offersHomeVisit',
  phone: 'offersPhoneConsult',
} as const;

@Injectable()
export class DoctorsService {
  constructor(private readonly prisma: PrismaService) {}

  async createOwnProfile(userId: string, dto: CreateDoctorProfileDto) {
    const existing = await this.prisma.doctorProfile.findUnique({
      where: { userId },
    });
    if (existing) {
      throw new ConflictException(
        'Doctor profile already exists for this user',
      );
    }
    return this.prisma.doctorProfile.create({
      data: { userId, ...dto },
    });
  }

  async updateOwnProfile(userId: string, dto: UpdateDoctorProfileDto) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { userId },
    });
    if (!profile) {
      throw new NotFoundException('No doctor profile to update yet');
    }
    return this.prisma.doctorProfile.update({
      where: { userId },
      data: dto,
    });
  }

  async findById(id: string) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { id },
      include: { user: { select: { name: true } } },
    });
    if (!profile) throw new NotFoundException('Doctor not found');
    return profile;
  }

  async search(query: SearchDoctorsDto) {
    const where: Prisma.DoctorProfileWhereInput = {};
    if (query.specialty) {
      where.specialty = { equals: query.specialty, mode: 'insensitive' };
    }
    if (query.serviceType) {
      where[SERVICE_TYPE_FIELD[query.serviceType]] = true;
    }

    const page = query.page ?? 1;
    const pageSize = query.pageSize ?? 10;

    const [items, total] = await this.prisma.$transaction([
      this.prisma.doctorProfile.findMany({
        where,
        orderBy: query.sort
          ? { [query.sort]: query.order ?? 'asc' }
          : undefined,
        skip: (page - 1) * pageSize,
        take: pageSize,
        include: { user: { select: { name: true } } },
      }),
      this.prisma.doctorProfile.count({ where }),
    ]);

    return { items, total, page, pageSize };
  }

  // Thrown by AppointmentsService too — keeps "is this my own profile"
  // in one place instead of duplicating the ownership check.
  async assertOwnProfile(userId: string, doctorProfileId: string) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { id: doctorProfileId },
    });
    if (!profile) throw new NotFoundException('Doctor not found');
    if (profile.userId !== userId) {
      throw new ForbiddenException('Not your doctor profile');
    }
    return profile;
  }
}
