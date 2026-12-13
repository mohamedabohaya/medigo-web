import { Global, Logger, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { cert, initializeApp, App } from 'firebase-admin/app';
import * as fs from 'fs';
import { FirestoreService } from './firestore.service';
import { FirebaseTokenService } from './firebase-token.service';
import { FIREBASE_ADMIN } from './firebase-admin.constants';

export { FIREBASE_ADMIN };

// Reads the Firebase Admin service-account key from
// FIREBASE_SERVICE_ACCOUNT_PATH (see .env.example). If that file doesn't
// exist yet — e.g. before the new medigo-web Firebase project has been
// created — this logs a warning instead of crashing the whole app on boot,
// so phase 0/1 work that doesn't need real auth still runs. Anything that
// actually calls FirebaseAuthGuard will fail clearly until the key is added.
const firebaseAdminProvider = {
  provide: FIREBASE_ADMIN,
  inject: [ConfigService],
  useFactory: (config: ConfigService): App | null => {
    const logger = new Logger('FirebaseAdmin');
    const keyPath = config.get<string>('FIREBASE_SERVICE_ACCOUNT_PATH');

    if (!keyPath || !fs.existsSync(keyPath)) {
      logger.warn(
        `No Firebase service-account key found at "${keyPath}" — ` +
          'Firebase-authenticated routes will reject requests until it is added (see README).',
      );
      return null;
    }

    const serviceAccount = JSON.parse(fs.readFileSync(keyPath, 'utf8'));
    return initializeApp({ credential: cert(serviceAccount) });
  },
};

@Global()
@Module({
  providers: [firebaseAdminProvider, FirestoreService, FirebaseTokenService],
  exports: [FIREBASE_ADMIN, FirestoreService, FirebaseTokenService],
})
export class FirebaseAdminModule {}
