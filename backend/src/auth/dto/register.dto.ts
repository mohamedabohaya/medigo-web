import { IsEmail, IsString, MinLength } from 'class-validator';
import { RegisterUserDto } from '../../users/dto/register-user.dto';

export class RegisterDto extends RegisterUserDto {
  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;
}
