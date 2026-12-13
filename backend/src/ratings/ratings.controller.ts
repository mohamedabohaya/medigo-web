import { Body, Controller, Post, Req } from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { CreateRatingDto } from './dto/create-rating.dto';
import { RatingsService } from './ratings.service';

@Roles(Role.PATIENT)
@Controller('ratings')
export class RatingsController {
  constructor(private readonly ratingsService: RatingsService) {}

  @Post()
  rate(@Req() req: Request, @Body() dto: CreateRatingDto) {
    return this.ratingsService.rate(req.user!.id, dto);
  }
}
