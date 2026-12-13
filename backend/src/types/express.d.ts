import { User } from '@prisma/client';

// FirebaseAuthGuard attaches the matching Postgres User row here, so any
// controller can read req.user without re-querying the database.
declare global {
  namespace Express {
    interface Request {
      user?: User;
    }
  }
}
