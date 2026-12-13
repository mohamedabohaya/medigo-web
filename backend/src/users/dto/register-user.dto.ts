import { IsOptional, IsString, MinLength } from 'class-validator';

// Email is never taken from the client — it comes from the verified
// Firebase ID token itself, which is the trustworthy source.
export class RegisterUserDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsOptional()
  @IsString()
  phone?: string;
}
