import {
  ArgumentsHost,
  BadRequestException,
  Catch,
  ExceptionFilter,
  HttpException,
  Injectable,
  PipeTransform,
} from '@nestjs/common';
import { Response } from 'express';
import { ZodError, ZodTypeAny } from 'zod';

/**
 * The single error shape every endpoint returns (docs/08-api-contracts.md §1).
 * Clients branch on `code`, never on the message text.
 */
export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly messageAr = message,
    readonly details?: Record<string, unknown>,
  ) {
    super(message);
  }
}

export function notFound(entity: string): ApiError {
  // Cross-tenant access also returns 404: never leak the existence of a record.
  return new ApiError(404, 'NOT_FOUND', `${entity} not found.`, 'العنصر غير موجود.');
}

@Catch()
export class ApiExceptionFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    const res = host.switchToHttp().getResponse<Response>();
    const requestId = res.getHeader('x-request-id')?.toString();

    if (exception instanceof ApiError) {
      res.status(exception.status).json({
        error: {
          code: exception.code,
          message: exception.message,
          messageAr: exception.messageAr,
          details: exception.details,
          requestId,
        },
      });
      return;
    }

    if (exception instanceof ZodError) {
      res.status(422).json({
        error: {
          code: 'VALIDATION_FAILED',
          message: 'Some fields are invalid.',
          messageAr: 'بعض الحقول غير صالحة.',
          details: exception.flatten().fieldErrors,
          requestId,
        },
      });
      return;
    }

    if (exception instanceof BadRequestException) {
      res.status(400).json({
        error: {
          code: 'BAD_REQUEST',
          message: 'The request could not be processed.',
          messageAr: 'تعذر تنفيذ الطلب.',
          requestId,
        },
      });
      return;
    }

    // Framework exceptions (unknown route, unsupported method, ...) keep their
    // status instead of degrading into a 500.
    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const code =
        status === 404
          ? 'NOT_FOUND'
          : status === 405
            ? 'METHOD_NOT_ALLOWED'
            : status === 429
              ? 'RATE_LIMITED'
              : 'HTTP_ERROR';
      res.status(status).json({
        error: {
          code,
          message: status === 404 ? 'Not found.' : 'The request could not be processed.',
          messageAr: status === 404 ? 'العنصر غير موجود.' : 'تعذر تنفيذ الطلب.',
          requestId,
        },
      });
      return;
    }

    // Never leak stack traces or SQL.
    console.error('[unhandled]', exception);
    res.status(500).json({
      error: {
        code: 'INTERNAL',
        message: 'Something went wrong.',
        messageAr: 'حدث خطأ غير متوقع.',
        requestId,
      },
    });
  }
}

/** Validates a body/query against a Zod schema and replaces it with the parsed value. */
@Injectable()
export class ZodPipe implements PipeTransform {
  constructor(private readonly schema: ZodTypeAny) {}

  transform(value: unknown): unknown {
    return this.schema.parse(value);
  }
}
