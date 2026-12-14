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

  // Data-URL strings, heavily compressed client-side (see
  // doctor_register_screen.dart) — Firestore caps a document at 1MiB, so
  // these stay small enough that five of them plus the text fields above
  // comfortably fit in one doctorRequests document.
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
