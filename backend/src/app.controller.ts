import { Controller, Get } from '@nestjs/common';
import { AppService } from './app.service';
import { Public } from './auth/public.decorator';

@Controller()
export class AppController {
  constructor(private readonly appService: AppService) {}

  // Public health check — proves the server is up without needing a
  // Firebase token, useful for deployment platforms' health probes too.
  @Public()
  @Get()
  getHello(): string {
    return this.appService.getHello();
  }
}
