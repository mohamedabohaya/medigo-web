import { Body, Controller, Delete, Get, Param, Post, Query, Req } from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Public } from '../auth/public.decorator';
import { Roles } from '../auth/roles.decorator';
import { CreateRatingDto } from './dto/create-rating.dto';
import { ListRatingsDto } from './dto/list-ratings.dto';
import { RatingsService } from './ratings.service';

@Controller('ratings')
export class RatingsController {
  constructor(private readonly ratingsService: RatingsService) {}

  @Roles(Role.PATIENT)
  @Post()
  rate(@Req() req: Request, @Body() dto: CreateRatingDto) {
    return this.ratingsService.rate(req.user!.id, dto);
  }

  // Public — a doctor's reviews are part of their public profile.
  @Public()
  @Get()
  list(@Query() query: ListRatingsDto) {
    return this.ratingsService.list(query);
  }

  @Roles(Role.ADMIN)
  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.ratingsService.remove(id);
  }
}
