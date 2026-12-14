import { Injectable } from '@nestjs/common';
import { Gender } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  // Omits the password hash — this is what ends up on request.user for
  // every authenticated request (see JwtAuthGuard), so it must never carry
  // the hash back out through an endpoint like GET /users/me.
  findById(id: string) {
    return this.prisma.user.findUnique({
      where: { id },
      omit: { password: true },
    });
  }

  // Backs PATCH /users/me — a patient editing their own profile.
  updateSelf(
    userId: string,
    params: {
      name?: string;
      phone?: string;
      birthDate?: string;
      gender?: Gender;
    },
  ) {
    const { birthDate, ...rest } = params;
    return this.prisma.user.update({
      where: { id: userId },
      data: {
        ...rest,
        birthDate: birthDate ? new Date(birthDate) : undefined,
      },
    });
  }
}
