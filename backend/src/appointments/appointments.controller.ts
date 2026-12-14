import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
} from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { AppointmentsService } from './appointments.service';
import { CreateAppointmentDto } from './dto/create-appointment.dto';
import { ListAppointmentsDto } from './dto/list-appointments.dto';

@Controller('appointments')
export class AppointmentsController {
  constructor(private readonly appointmentsService: AppointmentsService) {}

  @Roles(Role.PATIENT)
  @Post()
  book(@Req() req: Request, @Body() dto: CreateAppointmentDto) {
    return this.appointmentsService.book(req.user!.id, dto);
  }

  @Roles(Role.PATIENT)
  @Get('me')
  listMine(@Req() req: Request, @Query() query: ListAppointmentsDto) {
    return this.appointmentsService.listForPatient(req.user!.id, query);
  }

  @Roles(Role.DOCTOR)
  @Get('doctor/me')
  listForDoctor(@Req() req: Request, @Query() query: ListAppointmentsDto) {
    return this.appointmentsService.listForDoctorUser(req.user!.id, query);
  }

  @Roles(Role.PATIENT, Role.DOCTOR)
  @Patch(':id/cancel')
  cancel(@Req() req: Request, @Param('id') id: string) {
    return this.appointmentsService.cancel(req.user!.id, req.user!.role, id);
  }

  @Roles(Role.DOCTOR)
  @Patch(':id/done')
  markDone(@Req() req: Request, @Param('id') id: string) {
    return this.appointmentsService.markDone(req.user!.id, id);
  }

  // The Delete in CRUD — an admin hard-deleting an appointment record.
  // Distinct from cancel (a status flag the patient/doctor set themselves).
  @Roles(Role.ADMIN)
  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.appointmentsService.remove(id);
  }
}
