import { Injectable } from '@nestjs/common';
import { Role } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  findByFirebaseUid(firebaseUid: string) {
    return this.prisma.user.findUnique({ where: { firebaseUid } });
  }

  // Called once, right after a brand-new Firebase account's first
  // successful sign-in, to create the matching Postgres row (role defaults
  // to PATIENT — becoming a DOCTOR happens through the doctor-application +
  // admin-approval flow, not at signup).
  createForFirebaseUser(params: {
    firebaseUid: string;
    name: string;
    phone?: string;
    email?: string;
    role?: Role;
  }) {
    return this.prisma.user.create({
      data: { role: Role.PATIENT, ...params },
    });
  }
}
