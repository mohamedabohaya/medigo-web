import { ConflictException, Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Role, User } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import { PrismaService } from '../prisma/prisma.service';
import { LoginDto } from './dto/login.dto';
import { RegisterDto } from './dto/register.dto';

// The whole identity system: a Postgres row with a bcrypt-hashed password,
// issuing our own JWT instead of relying on Firebase Auth. Every account
// (patient or prospective doctor) gets a real User row the moment it
// registers — there's no more "account exists somewhere, Postgres row
// doesn't yet" gap to special-case, since Postgres is the only identity
// store now. Role starts at PATIENT either way; becoming a DOCTOR only
// happens once an admin approves a DoctorRequest (see AdminService).
@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
  ) {}

  async register(dto: RegisterDto) {
    const email = dto.email.trim().toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) {
      throw new ConflictException('This email is already registered');
    }

    const password = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email,
        password,
        role: Role.PATIENT,
        name: dto.name,
        phone: dto.phone,
        birthDate: dto.birthDate ? new Date(dto.birthDate) : undefined,
        gender: dto.gender,
      },
    });
    return this.issueToken(user);
  }

  async login(dto: LoginDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.user.findUnique({ where: { email } });
    if (!user?.password) {
      throw new UnauthorizedException('Invalid email or password');
    }

    const valid = await bcrypt.compare(dto.password, user.password);
    if (!valid) {
      throw new UnauthorizedException('Invalid email or password');
    }

    return this.issueToken(user);
  }

  private issueToken(user: User) {
    const token = this.jwtService.sign({ sub: user.id, role: user.role });
    const { password: _password, ...safeUser } = user;
    return { token, user: safeUser };
  }
}
