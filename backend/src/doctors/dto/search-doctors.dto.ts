import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

const SORTABLE_FIELDS = ['price', 'ratingAvg'] as const;
type SortableField = (typeof SORTABLE_FIELDS)[number];

// GET /doctors?specialty=...&sort=price&order=asc&page=1&pageSize=10 —
// the spec's "search, filtering, sorting, and pagination" requirement,
// done as real Prisma `where`/`orderBy`/`skip`/`take`, not a client-side
// filter over an unbounded result set (the gap flagged in the analysis doc).
export class SearchDoctorsDto {
  @IsOptional()
  @IsString()
  specialty?: string;

  @IsOptional()
  @IsIn(['clinic', 'home', 'phone'])
  serviceType?: 'clinic' | 'home' | 'phone';

  @IsOptional()
  @IsIn(SORTABLE_FIELDS)
  sort?: SortableField;

  @IsOptional()
  @IsIn(['asc', 'desc'])
  order?: 'asc' | 'desc' = 'asc';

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
