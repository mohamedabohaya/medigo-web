import {
  Body,
  Controller,
  Get,
  Post,
  Req,
  UnauthorizedException,
} from '@nestjs/common';
import { Request } from 'express';
import { Public } from '../auth/public.decorator';
import { extractBearerToken } from '../common/extract-bearer-token';
import { FirebaseTokenService } from '../firebase/firebase-token.service';
import { SubmitDoctorRequestDto } from './dto/submit-doctor-request.dto';
import { DoctorRequestsService } from './doctor-requests.service';

// Both routes are @Public() for the same reason as UsersController.register:
// a doctor applicant has no Postgres row yet (one is only created on
// admin approval), so FirebaseAuthGuard's normal lookup would reject them.
// Each route still verifies the ID token itself.
@Controller('doctor-requests')
export class DoctorRequestsController {
  constructor(
    private readonly doctorRequestsService: DoctorRequestsService,
    private readonly tokenService: FirebaseTokenService,
  ) {}

  @Public()
  @Post()
  async submit(@Req() req: Request, @Body() dto: SubmitDoctorRequestDto) {
    const { uid, email } = await this.verify(req);
    return this.doctorRequestsService.submit(uid, email, dto);
  }

  @Public()
  @Get('me')
  async mine(@Req() req: Request) {
    const { uid } = await this.verify(req);
    return this.doctorRequestsService.findLatestForUid(uid);
  }

  private async verify(req: Request) {
    const token = extractBearerToken(req);
    if (!token) {
      throw new UnauthorizedException(
        'Missing Authorization: Bearer <token> header',
      );
    }
    return this.tokenService.verify(token);
  }
}
