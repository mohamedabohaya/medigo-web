import { Body, Controller, Get, Post, Req } from '@nestjs/common';
import { Request } from 'express';
import { SubmitDoctorRequestDto } from './dto/submit-doctor-request.dto';
import { DoctorRequestsService } from './doctor-requests.service';

// A regular authenticated route now — every account has a real Postgres
// row from the moment it registers (see AuthService), so there's no more
// "no matching profile yet" gap to work around with @Public().
@Controller('doctor-requests')
export class DoctorRequestsController {
  constructor(
    private readonly doctorRequestsService: DoctorRequestsService,
  ) {}

  @Post()
  submit(@Req() req: Request, @Body() dto: SubmitDoctorRequestDto) {
    return this.doctorRequestsService.submit(req.user!.id, dto);
  }

  @Get('me')
  mine(@Req() req: Request) {
    return this.doctorRequestsService.findLatestForUser(req.user!.id);
  }
}
