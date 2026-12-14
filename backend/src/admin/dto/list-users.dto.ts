import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';
import { Role } from '@prisma/client';

const SORTABLE_FIELDS = ['createdAt', 'name', 'email'] as const;
type SortableField = (typeof SORTABLE_FIELDS)[number];

// GET /admin/users?role=DOCTOR&q=...&sort=createdAt&order=desc&page=1&pageSize=20
export class ListUsersDto {
  @IsOptional()
  @IsIn(Object.values(Role))
  role?: Role;

  // Free-text match against name, email, or phone.
  @IsOptional()
  @IsString()
  q?: string;

  @IsOptional()
  @IsIn(SORTABLE_FIELDS)
  sort?: SortableField = 'createdAt';

  @IsOptional()
  @IsIn(['asc', 'desc'])
  order?: 'asc' | 'desc' = 'desc';

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page: number = 1;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  pageSize: number = 20;
}
