import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Request } from 'express';
import { extractBearerToken } from '../common/extract-bearer-token';
import { FirebaseTokenService } from '../firebase/firebase-token.service';
import { UsersService } from '../users/users.service';
import { IS_PUBLIC_KEY } from './public.decorator';

// Registered globally (see app.module.ts) — this is what makes "enforce
// authorization on the server" true for every route except ones marked
// @Public(). It does two things a UI-only check never does:
//   1. Verifies the Firebase ID token's signature server-side (the
//      frontend cannot fake or skip this) via FirebaseTokenService.
//   2. Looks up the matching Postgres row so the request carries a real
//      role, not whatever the client claims.
@Injectable()
export class FirebaseAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly usersService: UsersService,
    private readonly tokenService: FirebaseTokenService,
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

    const { uid } = await this.tokenService.verify(token);

    const user = await this.usersService.findByFirebaseUid(uid);
    if (!user) {
      throw new UnauthorizedException(
        'Firebase account has no matching MediGo profile yet — call POST /users/register first',
      );
    }

    request.user = user;
    return true;
  }
}
