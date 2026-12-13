import {
  ArrayNotEmpty,
  ArrayMaxSize,
  IsArray,
  IsString,
} from 'class-validator';

// The spec's "bulk operation that creates/updates/imports/deletes multiple
// records in one user action" — an admin approves several pending doctor
// applications at once instead of one request per doctor.
export class BulkApproveDoctorRequestsDto {
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(100)
  @IsString({ each: true })
  requestIds: string[];
}
