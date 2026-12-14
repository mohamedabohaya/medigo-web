import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller';
import { AdminUsersController } from './admin-users.controller';
import { AdminService } from './admin.service';

@Module({
  controllers: [AdminController, AdminUsersController],
  providers: [AdminService],
})
export class AdminModule {}
