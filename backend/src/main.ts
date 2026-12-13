import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import { AppModule } from './app.module';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // Server-side validation on every request body, matching the client-side
  // validation already in the Flutter app — satisfies "client and
  // server-side validation" from the spec.
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));

  app.useGlobalFilters(new AllExceptionsFilter());

  app.enableCors(); // Flutter Web runs on a different origin during dev.

  await app.listen(process.env.PORT ?? 3000);
}
bootstrap();
