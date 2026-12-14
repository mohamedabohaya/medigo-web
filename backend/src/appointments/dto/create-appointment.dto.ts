import {
  IsDateString,
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  Min,
} from 'class-validator';
import { Gender, ServiceType } from '@prisma/client';

export class CreateAppointmentDto {
  @IsUUID()
  doctorId: string;

  @IsEnum(ServiceType)
  serviceType: ServiceType;

  @IsDateString()
  scheduledAt: string;

  // Only meaningful for HOME_VISIT — mirrors the address fields already in
  // the Flutter app's confirm_screen.dart.
  @IsOptional()
  @IsString()
  addressCity?: string;

  @IsOptional()
  @IsString()
  addressArea?: string;

  @IsOptional()
  @IsString()
  addressStreet?: string;

  @IsOptional()
  @IsString()
  addressBuilding?: string;

  @IsOptional()
  @IsString()
  addressFloor?: string;

  @IsOptional()
  @IsString()
  addressApartment?: string;

  @IsOptional()
  @IsString()
  addressLandmark?: string;

  // Only meaningful for PHONE_CONSULT.
  @IsOptional()
  @IsString()
  callType?: string;

  @IsOptional()
  @IsString()
  symptoms?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(120)
  patientAge?: number;

  @IsOptional()
  @IsEnum(Gender)
  patientGender?: Gender;

  @IsOptional()
  @IsString()
  patientPhone?: string;

  @IsOptional()
  @IsString()
  paymentAttachment?: string;

  @IsOptional()
  @IsString()
  paymentAttachmentType?: string;
}
