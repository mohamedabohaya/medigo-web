import { SetMetadata } from '@nestjs/common';

export const IS_PUBLIC_KEY = 'isPublic';

// Marks a route as not requiring a Firebase ID token — everything else is
// protected by default (FirebaseAuthGuard is registered globally).
export const Public = () => SetMetadata(IS_PUBLIC_KEY, true);
