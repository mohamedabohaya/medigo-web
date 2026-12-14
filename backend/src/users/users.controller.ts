import { Controller, Delete, Get, Patch, Body, Req } from '@nestjs/common';
import { Request } from 'express';
import { UpdateUserDto } from './dto/update-user.dto';
import { UsersService } from './users.service';

@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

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

  // The Delete in CRUD — a real self-service account deletion, not just
  // a sign-out.
  @Delete('me')
  deleteMe(@Req() req: Request) {
    return this.usersService.deleteSelf(req.user!.id);
  }
}
