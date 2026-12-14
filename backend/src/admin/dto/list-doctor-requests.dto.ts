import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

const SORTABLE_FIELDS = ['createdAt', 'name', 'specialty'] as const;
type SortableField = (typeof SORTABLE_FIELDS)[number];

// GET /admin/doctor-requests?status=pending&q=...&sort=createdAt&order=desc&page=1&pageSize=20
export class ListDoctorRequestsDto {
  @IsOptional()
  @IsIn(['pending', 'approved', 'rejected'])
  status?: 'pending' | 'approved' | 'rejected' = 'pending';

  // Free-text match against the applicant's name or specialty.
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
