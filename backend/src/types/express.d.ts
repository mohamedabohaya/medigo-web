import { User } from '@prisma/client';

// JwtAuthGuard attaches the matching Postgres User row here (password
// omitted — see UsersService.findById), so any controller can read
// req.user without re-querying the database.
declare global {
  namespace Express {
    interface Request {
      user?: Omit<User, 'password'>;
    }
  }
}
