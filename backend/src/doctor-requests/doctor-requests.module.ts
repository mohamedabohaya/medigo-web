import { Module } from '@nestjs/common';
import { DoctorRequestsController } from './doctor-requests.controller';
import { DoctorRequestsService } from './doctor-requests.service';

@Module({
  controllers: [DoctorRequestsController],
  providers: [DoctorRequestsService],
})
export class DoctorRequestsModule {}
