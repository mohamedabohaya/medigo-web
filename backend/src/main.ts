import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import { json, urlencoded } from 'express';
import { AppModule } from './app.module';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';

async function bootstrap() {
  // bodyParser: false + our own json()/urlencoded() below, since the
  // default Express body-parser limit (100kb) is too small for the
  // base64 photos doctor profiles and applications now carry.
  const app = await NestFactory.create(AppModule, { bodyParser: false });
  app.use(json({ limit: '5mb' }));
  app.use(urlencoded({ extended: true, limit: '5mb' }));

  // Server-side validation on every request body, matching the client-side
  // validation already in the Flutter app — satisfies "client and
  // server-side validation" from the spec.
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));

  app.useGlobalFilters(new AllExceptionsFilter());

  app.enableCors(); // Flutter Web runs on a different origin during dev.

  await app.listen(process.env.PORT ?? 3000);
}
bootstrap();
