import {
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import type { App } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FIREBASE_ADMIN } from './firebase-admin.constants';

export interface VerifiedToken {
  uid: string;
  email?: string;
}

// The one place that actually calls verifyIdToken — both FirebaseAuthGuard
// (existing users) and the self-registration endpoint (brand-new users,
// who have no Postgres row yet so the guard can't apply to them) share it.
@Injectable()
export class FirebaseTokenService {
  constructor(
    @Inject(FIREBASE_ADMIN) private readonly firebaseApp: App | null,
  ) {}

  async verify(token: string): Promise<VerifiedToken> {
    if (!this.firebaseApp) {
      throw new ServiceUnavailableException(
        'Firebase Admin is not configured yet (see FIREBASE_SERVICE_ACCOUNT_PATH in .env)',
      );
    }
    try {
      const decoded = await getAuth(this.firebaseApp).verifyIdToken(token);
      return { uid: decoded.uid, email: decoded.email };
    } catch {
      throw new UnauthorizedException('Invalid or expired Firebase ID token');
    }
  }
}
