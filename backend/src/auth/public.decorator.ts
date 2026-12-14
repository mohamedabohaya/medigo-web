import { SetMetadata } from '@nestjs/common';

export const IS_PUBLIC_KEY = 'isPublic';

// Marks a route as not requiring a login token — everything else is
// protected by default (JwtAuthGuard is registered globally).
export const Public = () => SetMetadata(IS_PUBLIC_KEY, true);
