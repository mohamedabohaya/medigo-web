import { PartialType } from '@nestjs/mapped-types';
import { RegisterUserDto } from './register-user.dto';

// Everything from RegisterUserDto is editable afterwards too — same
// fields, just all optional for a partial PATCH /users/me.
export class UpdateUserDto extends PartialType(RegisterUserDto) {}
