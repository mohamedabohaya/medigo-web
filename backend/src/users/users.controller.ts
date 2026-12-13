import { Controller, Get, Req } from '@nestjs/common';
import { Request } from 'express';

// A first real protected endpoint: proves the auth guard, the roles guard,
// and the Prisma-backed user lookup all work together end to end. The
// frontend's "who am I / what's my role" check (needed on every page load)
// will call this.
@Controller('users')
export class UsersController {
  @Get('me')
  me(@Req() req: Request) {
    return req.user;
  }
}
