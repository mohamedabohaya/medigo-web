import { SetMetadata } from '@nestjs/common';
import { Role } from '@prisma/client';

export const ROLES_KEY = 'roles';

// @Roles(Role.ADMIN) on a controller or handler — RolesGuard enforces it.
// No decorator at all = any authenticated role may call it.
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);
