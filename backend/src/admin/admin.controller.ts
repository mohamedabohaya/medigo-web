import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
} from '@nestjs/common';
import { Role } from '@prisma/client';
import { Roles } from '../auth/roles.decorator';
import { AdminService } from './admin.service';
import { BulkApproveDoctorRequestsDto } from './dto/bulk-approve-doctor-requests.dto';
import { BulkRejectDoctorRequestsDto } from './dto/bulk-reject-doctor-requests.dto';
import { ListDoctorRequestsDto } from './dto/list-doctor-requests.dto';

// Every endpoint here requires the ADMIN role — enforced by RolesGuard,
// server-side, not by hiding an admin button in the UI.
@Roles(Role.ADMIN)
@Controller('admin/doctor-requests')
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  // Real search/filter/sort/pagination (requirement 8), not a hardcoded
  // top-50 of only pending requests.
  @Get()
  list(@Query() query: ListDoctorRequestsDto) {
    return this.adminService.listDoctorRequests(query);
  }

  @Post('bulk-approve')
  bulkApprove(@Body() dto: BulkApproveDoctorRequestsDto) {
    return this.adminService.bulkApprove(dto.requestIds);
  }

  @Post('bulk-reject')
  bulkReject(@Body() dto: BulkRejectDoctorRequestsDto) {
    return this.adminService.bulkReject(dto.requestIds, dto.reason);
  }

  // The Delete in CRUD — withdraws/removes a request record entirely
  // (e.g. a duplicate or erroneous application), distinct from reject
  // (which keeps the record, marked rejected).
  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.adminService.deleteDoctorRequest(id);
  }
}
