import {
  IsDateString,
  IsEnum,
  IsOptional,
  IsString,
  IsUUID,
} from 'class-validator';
import { ServiceType } from '@prisma/client';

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
}
