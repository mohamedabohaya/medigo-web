import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
} from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Public } from '../auth/public.decorator';
import { Roles } from '../auth/roles.decorator';
import { CreateDoctorProfileDto } from './dto/create-doctor-profile.dto';
import { SearchDoctorsDto } from './dto/search-doctors.dto';
import { UpdateDoctorProfileDto } from './dto/update-doctor-profile.dto';
import { DoctorsService } from './doctors.service';

@Controller('doctors')
export class DoctorsController {
  constructor(private readonly doctorsService: DoctorsService) {}

  // Anyone can browse/search doctors — no login needed to look around.
  @Public()
  @Get()
  search(@Query() query: SearchDoctorsDto) {
    return this.doctorsService.search(query);
  }

  // Must come before GET :id — otherwise "me" would be matched as an id.
  @Roles(Role.DOCTOR)
  @Get('me')
  getOwnProfile(@Req() req: Request) {
    return this.doctorsService.findByUserId(req.user!.id);
  }

  @Public()
  @Get(':id')
  findOne(@Param('id') id: string) {
    return this.doctorsService.findById(id);
  }

  @Roles(Role.DOCTOR)
  @Post('me')
  createOwnProfile(@Req() req: Request, @Body() dto: CreateDoctorProfileDto) {
    return this.doctorsService.createOwnProfile(req.user!.id, dto);
  }

  @Roles(Role.DOCTOR)
  @Patch('me')
  updateOwnProfile(@Req() req: Request, @Body() dto: UpdateDoctorProfileDto) {
    return this.doctorsService.updateOwnProfile(req.user!.id, dto);
  }
}
