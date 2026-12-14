import { IsOptional, IsString, MinLength } from 'class-validator';

// userId is never taken from the client — it comes from the authenticated
// request (req.user, set by JwtAuthGuard), same principle as everywhere
// else a request acts on "my own" data.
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

  // Data-URL strings, heavily compressed client-side (see
  // doctor_register_screen.dart) — kept well under the request body's
  // 5mb limit (see main.ts) even with all five stored as @db.Text.
  @IsOptional()
  @IsString()
  personalPhoto?: string;

  @IsOptional()
  @IsString()
  nationalIdPhoto?: string;

  @IsOptional()
  @IsString()
  graduationCertificate?: string;

  @IsOptional()
  @IsString()
  licensePhoto?: string;

  @IsOptional()
  @IsString()
  experienceCertificate?: string;
}
