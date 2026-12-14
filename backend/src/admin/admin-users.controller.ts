import { Controller, Delete, Get, Param, Query } from '@nestjs/common';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { AdminService } from './admin.service';
import { ListUsersDto } from './dto/list-users.dto';

// Admin-only account management — gives the ADMIN role a real place to
// list and remove accounts, server-side (requirements 2, 4, 8).
@Roles(Role.ADMIN)
@Controller('admin/users')
export class AdminUsersController {
  constructor(private readonly adminService: AdminService) {}

  @Get()
  list(@Query() query: ListUsersDto) {
    return this.adminService.listUsers(query);
  }

  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.adminService.deleteUser(id);
  }
}
