import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Reflector } from '@nestjs/core';
import { Request } from 'express';
import { extractBearerToken } from '../common/extract-bearer-token';
import { UsersService } from '../users/users.service';
import { IS_PUBLIC_KEY } from './public.decorator';

// Registered globally (see auth.module.ts) — this is what makes "enforce
// authorization on the server" true for every route except ones marked
// @Public(). It does two things a UI-only check never does:
//   1. Verifies the JWT's signature server-side (the frontend cannot fake
//      or skip this).
//   2. Looks up the matching Postgres row so the request carries a real,
//      current role, not whatever a (possibly stale) token claims.
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly usersService: UsersService,
    private readonly jwtService: JwtService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const request = context.switchToHttp().getRequest<Request>();
    const token = extractBearerToken(request);
    if (!token) {
      throw new UnauthorizedException(
        'Missing Authorization: Bearer <token> header',
      );
    }

    let payload: { sub: string };
    try {
      payload = this.jwtService.verify(token);
    } catch {
      throw new UnauthorizedException('Invalid or expired token');
    }

    const user = await this.usersService.findById(payload.sub);
    if (!user) {
      throw new UnauthorizedException('No matching MediGo account');
    }

    request.user = user;
    return true;
  }
}
