import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from './app.module';
import { ApiExceptionFilter } from './common/api-error';
import { rateLimit } from './common/rate-limit.middleware';
import { PersistenceService } from './store/persistence.service';
import { StoreService } from './store/store.service';

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    logger: ['log', 'warn', 'error'],
  });

  // CVs arrive as base64 JSON, so the default 100 kB parser limit is too small.
  // The 5 MB ceiling that actually matters is enforced in the controller.
  app.useBodyParser('json', { limit: '10mb' });

  app.setGlobalPrefix('api');
  // CORS_ORIGINS is a comma-separated allow-list (the hosted web app). With no
  // value the API stays open, which is what local development needs.
  const allowedOrigins = (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
  app.enableCors(allowedOrigins.length ? { origin: allowedOrigins } : { origin: true });

  // Brute-force protection on the two doors people guess against.
  app.use('/api/v1/auth/login', rateLimit({ windowMs: 15 * 60_000, max: 20 }));
  app.use('/api/v1/auth/password/forgot', rateLimit({ windowMs: 15 * 60_000, max: 5 }));
  app.use('/api/v1/auth/register/verify-otp', rateLimit({ windowMs: 15 * 60_000, max: 10 }));
  app.useGlobalFilters(new ApiExceptionFilter());
  app.enableShutdownHooks();

  // With PERSISTENCE=prisma the working set is written back after every
  // mutating request, so a restart resumes where the last one stopped.
  const persistence = app.get(PersistenceService);
  if (persistence.enabled) {
    app.use((req: { method: string }, res: { on: (event: string, cb: () => void) => void }, next: () => void) => {
      if (req.method !== 'GET' && req.method !== 'HEAD') {
        res.on('finish', () => persistence.scheduleFlush());
      }
      next();
    });
  }

  // An empty PORT= in the environment must fall back to 3000, not listen on 0.
  const port = Number(process.env.PORT ?? '') || 3000;
  await app.listen(port, '0.0.0.0');

  const logger = new Logger('Bootstrap');
  const store = app.get(StoreService);

  logger.log(`API listening on 0.0.0.0:${port}/api/v1  (health: /api/health)`);
  logger.log(
    persistence.enabled
      ? 'Persistence: prisma — PostgreSQL, data survives restarts'
      : `Persistence: ${process.env.PERSISTENCE ?? 'memory'} — seeded fixtures, resets on restart`,
  );

  if (store.devActivationToken) {
    logger.log(
      `Invited restaurant account (${store.devActivationForPhone}) activation token: ${store.devActivationToken}`,
    );
  }
}

void bootstrap();
