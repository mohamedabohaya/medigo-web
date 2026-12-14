import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { GeocodingService } from '../geocoding/geocoding.service';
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
  constructor(
    private readonly prisma: PrismaService,
    private readonly geocoding: GeocodingService,
  ) {}

  async createOwnProfile(userId: string, dto: CreateDoctorProfileDto) {
    const existing = await this.prisma.doctorProfile.findUnique({
      where: { userId },
    });
    if (existing) {
      throw new ConflictException(
        'Doctor profile already exists for this user',
      );
    }
    const coords = await this.geocodeClinicAddress(dto);
    return this.prisma.doctorProfile.create({
      data: { userId, ...dto, ...coords },
    });
  }

  async updateOwnProfile(userId: string, dto: UpdateDoctorProfileDto) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { userId },
    });
    if (!profile) {
      throw new NotFoundException('No doctor profile to update yet');
    }
    const coords = await this.geocodeClinicAddress(dto);
    return this.prisma.doctorProfile.update({
      where: { userId },
      data: { ...dto, ...coords },
    });
  }

  // Re-geocodes only when at least one address field was actually sent —
  // so an unrelated update (e.g. just the price) doesn't trigger a
  // needless external call, and a partial update never clears the
  // existing coordinates by omission.
  private async geocodeClinicAddress(dto: {
    clinicCity?: string;
    clinicArea?: string;
    clinicStreet?: string;
  }) {
    const parts = [dto.clinicStreet, dto.clinicArea, dto.clinicCity].filter(
      Boolean,
    );
    if (parts.length === 0) return {};

    const coords = await this.geocoding.geocode(parts.join(', '));
    if (!coords) return {};
    return { clinicLat: coords.lat, clinicLng: coords.lng };
  }

  async findById(id: string) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { id },
      include: { user: { select: { name: true } } },
    });
    if (!profile) throw new NotFoundException('Doctor not found');
    return profile;
  }

  async findByUserId(userId: string) {
    const profile = await this.prisma.doctorProfile.findUnique({
      where: { userId },
      include: { user: { select: { name: true } } },
    });
    if (!profile) throw new NotFoundException('No doctor profile yet');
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
    if (query.q) {
      where.OR = [
        { specialty: { contains: query.q, mode: 'insensitive' } },
        { displayName: { contains: query.q, mode: 'insensitive' } },
        { clinicName: { contains: query.q, mode: 'insensitive' } },
        { user: { name: { contains: query.q, mode: 'insensitive' } } },
      ];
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
