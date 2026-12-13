import { Body, Controller, Get, Param, Post, Req } from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { AnswerQuestionDto } from './dto/answer-question.dto';
import { CreateQuestionDto } from './dto/create-question.dto';
import { QuestionsService } from './questions.service';

@Controller('questions')
export class QuestionsController {
  constructor(private readonly questionsService: QuestionsService) {}

  @Roles(Role.PATIENT)
  @Post()
  ask(@Req() req: Request, @Body() dto: CreateQuestionDto) {
    return this.questionsService.ask(req.user!.id, req.user!.name, dto);
  }

  @Roles(Role.PATIENT)
  @Get('me')
  listMine(@Req() req: Request) {
    return this.questionsService.listMine(req.user!.id);
  }

  @Roles(Role.DOCTOR)
  @Get('doctor/me')
  listForDoctor(@Req() req: Request) {
    return this.questionsService.listForDoctorUser(req.user!.id);
  }

  @Roles(Role.DOCTOR)
  @Post(':id/answer')
  answer(
    @Req() req: Request,
    @Param('id') id: string,
    @Body() dto: AnswerQuestionDto,
  ) {
    return this.questionsService.answer(req.user!.id, id, dto);
  }
}
