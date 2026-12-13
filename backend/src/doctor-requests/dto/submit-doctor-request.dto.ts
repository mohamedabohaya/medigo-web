import { IsOptional, IsString, MinLength } from 'class-validator';

// Email and the Firebase UID are never taken from the client — they come
// from the verified Firebase ID token itself (see DoctorRequestsController),
// the same principle as RegisterUserDto for patients.
export class SubmitDoctorRequestDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsString()
  @MinLength(2)
  specialty: string;

  @IsOptional()
  @IsString()
  nationalId?: string;

  @IsOptional()
  @IsString()
  birthDate?: string;

  @IsOptional()
  @IsString()
  gender?: string;

  @IsOptional()
  @IsString()
  university?: string;

  @IsOptional()
  @IsString()
  graduationYear?: string;

  @IsOptional()
  @IsString()
  licenseNo?: string;

  @IsOptional()
  @IsString()
  experienceYears?: string;

  @IsOptional()
  @IsString()
  currentWork?: string;
}
