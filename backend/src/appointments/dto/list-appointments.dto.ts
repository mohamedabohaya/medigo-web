import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';

const STATUSES = ['PENDING', 'CONFIRMED', 'DONE', 'CANCELLED'] as const;
const SORTABLE_FIELDS = ['scheduledAt', 'createdAt'] as const;

export class ListAppointmentsDto {
  // Filter (requirement 8) — narrows a patient's/doctor's own list by
  // booking status, instead of only ever returning everything.
  @IsOptional()
  @IsIn(STATUSES)
  status?: (typeof STATUSES)[number];

  @IsOptional()
  @IsIn(SORTABLE_FIELDS)
  sort?: (typeof SORTABLE_FIELDS)[number];

  @IsOptional()
  @IsIn(['asc', 'desc'])
  order?: 'asc' | 'desc';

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
  pageSize: number = 10;
}
