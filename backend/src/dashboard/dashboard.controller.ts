import { Controller, Get, Req } from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { DashboardService } from './dashboard.service';

@Controller('dashboard')
export class DashboardController {
  constructor(private readonly dashboardService: DashboardService) {}

  @Roles(Role.DOCTOR)
  @Get('doctor/me')
  forDoctor(@Req() req: Request) {
    return this.dashboardService.forDoctor(req.user!.id);
  }

  @Roles(Role.ADMIN)
  @Get('admin')
  forAdmin() {
    return this.dashboardService.forAdmin();
  }
}
