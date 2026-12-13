import {
  CanActivate,
  ExecutionContext,
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Request } from 'express';
import type { App } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FIREBASE_ADMIN } from '../firebase/firebase-admin.constants';
import { UsersService } from '../users/users.service';
import { IS_PUBLIC_KEY } from './public.decorator';

// Registered globally (see app.module.ts) — this is what makes "enforce
// authorization on the server" true for every route except ones marked
// @Public(). It does two things a UI-only check never does:
//   1. Verifies the Firebase ID token's signature server-side (the
//      frontend cannot fake or skip this).
//   2. Looks up the matching Postgres row so the request carries a real
//      role, not whatever the client claims.
@Injectable()
export class FirebaseAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly usersService: UsersService,
    @Inject(FIREBASE_ADMIN) private readonly firebaseApp: App | null,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    if (!this.firebaseApp) {
      throw new ServiceUnavailableException(
        'Firebase Admin is not configured yet (see FIREBASE_SERVICE_ACCOUNT_PATH in .env)',
      );
    }

    const request = context.switchToHttp().getRequest<Request>();
    const token = this.extractBearerToken(request);
    if (!token) {
      throw new UnauthorizedException(
        'Missing Authorization: Bearer <token> header',
      );
    }

    let uid: string;
    try {
      const decoded = await getAuth(this.firebaseApp).verifyIdToken(token);
      uid = decoded.uid;
    } catch {
      throw new UnauthorizedException('Invalid or expired Firebase ID token');
    }

    const user = await this.usersService.findByFirebaseUid(uid);
    if (!user) {
      throw new UnauthorizedException(
        'Firebase account has no matching MediGo profile yet',
      );
    }

    request.user = user;
    return true;
  }

  private extractBearerToken(request: Request): string | null {
    const header = request.headers.authorization;
    if (!header?.startsWith('Bearer ')) return null;
    return header.slice('Bearer '.length).trim() || null;
  }
}
