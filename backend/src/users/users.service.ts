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

  // The frontend calls this right after Firebase sign-up, with the fresh
  // ID token — see UsersController.register. Idempotent: a repeat call
  // (e.g. the app retrying after a dropped connection) just returns the
  // existing row instead of erroring, since there is nothing unsafe about
  // "registering" twice.
  async registerSelf(params: {
    firebaseUid: string;
    email?: string;
    name: string;
    phone?: string;
  }) {
    const existing = await this.findByFirebaseUid(params.firebaseUid);
    if (existing) return existing;
    return this.createForFirebaseUser(params);
  }
}
