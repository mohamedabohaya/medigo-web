import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  Req,
} from '@nestjs/common';
import { Request } from 'express';
import { Role } from '@prisma/client';
import { Public } from '../auth/public.decorator';
import { Roles } from '../auth/roles.decorator';
import { AnswerQuestionDto } from './dto/answer-question.dto';
import { CreateQuestionDto } from './dto/create-question.dto';
import { ListDoctorQuestionsDto } from './dto/list-doctor-questions.dto';
import { QuestionsService } from './questions.service';

@Controller('questions')
export class QuestionsController {
  constructor(private readonly questionsService: QuestionsService) {}

  @Roles(Role.PATIENT)
  @Post()
  ask(@Req() req: Request, @Body() dto: CreateQuestionDto) {
    return this.questionsService.ask(req.user!.id, dto);
  }

  @Roles(Role.PATIENT)
  @Get('me')
  listMine(@Req() req: Request) {
    return this.questionsService.listMine(req.user!.id);
  }

  @Roles(Role.DOCTOR)
  @Get('doctor/me')
  listForDoctor(@Req() req: Request, @Query() query: ListDoctorQuestionsDto) {
    return this.questionsService.listForDoctorUser(req.user!.id, query);
  }

  // The Delete in CRUD — the patient who asked can withdraw their own
  // question.
  @Roles(Role.PATIENT)
  @Delete(':id')
  remove(@Req() req: Request, @Param('id') id: string) {
    return this.questionsService.delete(req.user!.id, id);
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

  // Public — a doctor's answered Q&A is part of their public profile,
  // shown on doctor_details_screen.dart to any visitor.
  @Public()
  @Get('doctor/:doctorId/answered')
  listAnswered(@Param('doctorId') doctorId: string) {
    return this.questionsService.listAnsweredForDoctor(doctorId);
  }
}
