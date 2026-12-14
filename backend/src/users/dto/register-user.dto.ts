import { Gender } from '@prisma/client';
import { IsDateString, IsEnum, IsOptional, IsString, MinLength } from 'class-validator';

// The profile fields shared by sign-up (see auth/dto/register.dto.ts,
// which adds email/password) and PATCH /users/me (see UpdateUserDto).
export class RegisterUserDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsOptional()
  @IsString()
  phone?: string;

  @IsOptional()
  @IsDateString()
  birthDate?: string;

  @IsOptional()
  @IsEnum(Gender)
  gender?: Gender;
}
