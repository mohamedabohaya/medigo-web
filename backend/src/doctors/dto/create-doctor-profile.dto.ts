import {
  IsArray,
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
  @IsOptional()
  @IsString()
  displayName?: string;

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
  @IsNumber()
  @IsPositive()
  priceHomeVisit?: number;

  @IsOptional()
  @IsNumber()
  @IsPositive()
  pricePhoneConsult?: number;

  @IsOptional()
  @IsString()
  clinicName?: string;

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

  @IsOptional()
  @IsString()
  waitingTime?: string;

  @IsOptional()
  @IsString()
  bankPalestineNumber?: string;

  @IsOptional()
  @IsString()
  jawwalPayNumber?: string;

  // Data-URL strings (image_picker on the frontend already compresses
  // before sending) — Postgres has no document-size cap like Firestore,
  // so these are stored as-is rather than pushed to object storage.
  @IsOptional()
  @IsString()
  personalImage?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  clinicImages?: string[];

  @IsOptional()
  @IsArray()
  availableTimes?: { day: string; from: string; to: string }[];
}
