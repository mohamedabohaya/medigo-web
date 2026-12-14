import {
  Body,
  Controller,
  Get,
  Patch,
  Post,
  Req,
  UnauthorizedException,
} from '@nestjs/common';
import { Request } from 'express';
import { Public } from '../auth/public.decorator';
import { extractBearerToken } from '../common/extract-bearer-token';
import { FirebaseTokenService } from '../firebase/firebase-token.service';
import { RegisterUserDto } from './dto/register-user.dto';
import { UpdateUserDto } from './dto/update-user.dto';
import { UsersService } from './users.service';

@Controller('users')
export class UsersController {
  constructor(
    private readonly usersService: UsersService,
    private readonly tokenService: FirebaseTokenService,
  ) {}

  // Public because a brand-new Firebase account has no Postgres row yet,
  // so FirebaseAuthGuard's normal "look up the user" step would reject it.
  // This still verifies the token itself — it just doesn't require a
  // matching row to already exist. The frontend calls this once, right
  // after Firebase sign-up, before anything else.
  @Public()
  @Post('register')
  async register(@Req() req: Request, @Body() dto: RegisterUserDto) {
    const token = extractBearerToken(req);
    if (!token) {
      throw new UnauthorizedException(
        'Missing Authorization: Bearer <token> header',
      );
    }
    const { uid, email } = await this.tokenService.verify(token);
    return this.usersService.registerSelf({ firebaseUid: uid, email, ...dto });
  }

  // A first real protected endpoint: proves the auth guard, the roles
  // guard, and the Prisma-backed user lookup all work together.
  @Get('me')
  me(@Req() req: Request) {
    return req.user;
  }

  // Lets a signed-in user (any role) edit their own name/phone/birthDate/
  // gender — the "personal information" patients couldn't view or edit
  // before this endpoint existed.
  @Patch('me')
  updateMe(@Req() req: Request, @Body() dto: UpdateUserDto) {
    return this.usersService.updateSelf(req.user!.id, dto);
  }
}
