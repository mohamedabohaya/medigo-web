import {
  Inject,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { App } from 'firebase-admin/app';
import { Firestore, getFirestore } from 'firebase-admin/firestore';
import { FIREBASE_ADMIN } from './firebase-admin.constants';

// The only place in the backend that touches Firestore — per the proposed
// architecture, Flutter Web never talks to Firestore directly, only
// through this API, using this one Admin SDK connection.
@Injectable()
export class FirestoreService {
  constructor(
    @Inject(FIREBASE_ADMIN) private readonly firebaseApp: App | null,
  ) {}

  get db(): Firestore {
    if (!this.firebaseApp) {
      throw new ServiceUnavailableException(
        'Firebase Admin is not configured yet (see FIREBASE_SERVICE_ACCOUNT_PATH in .env)',
      );
    }
    return getFirestore(this.firebaseApp);
  }
}
