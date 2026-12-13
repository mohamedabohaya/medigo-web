import { Body, Controller, Get, Post } from '@nestjs/common';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { AdminService } from './admin.service';
import { BulkApproveDoctorRequestsDto } from './dto/bulk-approve-doctor-requests.dto';
import { BulkRejectDoctorRequestsDto } from './dto/bulk-reject-doctor-requests.dto';

// Every endpoint here requires the ADMIN role — enforced by RolesGuard,
// server-side, not by hiding an admin button in the UI.
@Roles(Role.ADMIN)
@Controller('admin/doctor-requests')
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Get()
  listPending() {
    return this.adminService.listPendingDoctorRequests();
  }

  @Post('bulk-approve')
  bulkApprove(@Body() dto: BulkApproveDoctorRequestsDto) {
    return this.adminService.bulkApprove(dto.requestIds);
  }

  @Post('bulk-reject')
  bulkReject(@Body() dto: BulkRejectDoctorRequestsDto) {
    return this.adminService.bulkReject(dto.requestIds, dto.reason);
  }
}
