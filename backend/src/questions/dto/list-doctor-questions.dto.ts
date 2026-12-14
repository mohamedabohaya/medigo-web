import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';

const SORTABLE_FIELDS = ['createdAt', 'status'] as const;
type SortableField = (typeof SORTABLE_FIELDS)[number];

// GET /questions/doctor/me?status=waiting&sort=createdAt&order=desc&page=1&pageSize=20
export class ListDoctorQuestionsDto {
  @IsOptional()
  @IsIn(['waiting', 'answered'])
  status?: 'waiting' | 'answered';

  @IsOptional()
  @IsIn(SORTABLE_FIELDS)
  sort?: SortableField;

  @IsOptional()
  @IsIn(['asc', 'desc'])
  order?: 'asc' | 'desc';

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  pageSize?: number;
}
