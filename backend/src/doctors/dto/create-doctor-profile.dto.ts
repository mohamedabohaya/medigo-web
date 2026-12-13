import {
  IsBoolean,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  MinLength,
} from 'class-validator';

// Submitted once, after an admin has approved the doctor's application
// (see AdminModule, a later increment) — this is "completing the clinic
// profile" from MODIFICATIONS_AR.txt, not the application itself.
export class CreateDoctorProfileDto {
  @IsString()
  @MinLength(2)
  specialty: string;

  @IsOptional()
  @IsString()
  subSpecialty?: string;

  @IsOptional()
  @IsString()
  bio?: string;

  @IsNumber()
  @IsPositive()
  price: number;

  @IsOptional()
  @IsString()
  clinicCity?: string;

  @IsOptional()
  @IsString()
  clinicArea?: string;

  @IsOptional()
  @IsString()
  clinicStreet?: string;

  @IsOptional()
  @IsBoolean()
  offersClinicVisit?: boolean;

  @IsOptional()
  @IsBoolean()
  offersHomeVisit?: boolean;

  @IsOptional()
  @IsBoolean()
  offersPhoneConsult?: boolean;
}
