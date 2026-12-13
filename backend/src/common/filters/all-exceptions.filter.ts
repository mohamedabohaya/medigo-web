import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Request, Response } from 'express';

// One place that turns every thrown error — HttpException or not — into
// the same JSON shape, and logs the ones that aren't expected client
// errors. Satisfies "consistent error handling and logging".
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger('ExceptionFilter');

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    const isHttpException = exception instanceof HttpException;
    const status = isHttpException
      ? exception.getStatus()
      : HttpStatus.INTERNAL_SERVER_ERROR;

    if (!isHttpException) {
      this.logger.error(
        `Unhandled exception on ${request.method} ${request.url}`,
        (exception as Error)?.stack,
      );
    }

    // Nest's built-in exceptions already respond with {message, error,
    // statusCode} — flatten into that shape instead of nesting it, so
    // every error (ours or Nest's own ValidationPipe/guard errors) looks
    // the same to the frontend.
    const nestResponse = isHttpException ? exception.getResponse() : null;
    const message =
      typeof nestResponse === 'object' && nestResponse !== null
        ? (nestResponse as Record<string, unknown>).message
        : (nestResponse ?? 'Internal server error');

    response.status(status).json({
      statusCode: status,
      path: request.url,
      timestamp: new Date().toISOString(),
      message,
    });
  }
}
