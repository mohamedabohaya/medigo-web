import { ExecutionContext } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Role } from '@prisma/client';
import { RolesGuard } from './roles.guard';

function contextWithUser(role: Role | undefined): ExecutionContext {
  return {
    getHandler: () => ({}),
    getClass: () => ({}),
    switchToHttp: () => ({
      getRequest: () => ({ user: role ? { role } : undefined }),
    }),
  } as unknown as ExecutionContext;
}

describe('RolesGuard', () => {
  function guardWithRequiredRoles(required: Role[] | undefined) {
    const reflector = {
      getAllAndOverride: () => required,
    } as unknown as Reflector;
    return new RolesGuard(reflector);
  }

  it('allows the request when the route has no @Roles() restriction', () => {
    const guard = guardWithRequiredRoles(undefined);
    expect(guard.canActivate(contextWithUser(Role.PATIENT))).toBe(true);
  });

  it('allows the request when the user has one of the required roles', () => {
    const guard = guardWithRequiredRoles([Role.ADMIN, Role.DOCTOR]);
    expect(guard.canActivate(contextWithUser(Role.DOCTOR))).toBe(true);
  });

  it('rejects the request when the user has a different role', () => {
    const guard = guardWithRequiredRoles([Role.ADMIN]);
    expect(() => guard.canActivate(contextWithUser(Role.PATIENT))).toThrow(
      /Requires one of role/,
    );
  });

  it('rejects the request when there is no authenticated user', () => {
    const guard = guardWithRequiredRoles([Role.ADMIN]);
    expect(() => guard.canActivate(contextWithUser(undefined))).toThrow();
  });
});
