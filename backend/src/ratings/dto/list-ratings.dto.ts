import { Type } from 'class-transformer';
import { IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

// GET /ratings?doctorId=...&page=1&pageSize=20 — a doctor's public review
// list, with real pagination (requirement 8), not an unbounded fetch.
export class ListRatingsDto {
  @IsOptional()
  @IsString()
  doctorId?: string;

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
