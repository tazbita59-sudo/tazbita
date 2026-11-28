import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { ApiError } from '../common/api-error';
import { AccountType } from '../store/store.service';
import { AuthService, SessionPayload } from './auth.service';

export interface Principal {
  userId: string;
  accountType: AccountType;
  sessionId: string;
  session: SessionPayload;
}

export const REQUIRED_CAPS = 'required_capabilities';
export const REQUIRED_ACCOUNT_TYPES = 'required_account_types';

/** Declares the capability a route needs (docs/06 §2). */
export const RequireCaps = (...caps: string[]) => SetMetadata(REQUIRED_CAPS, caps);

/** Declares the account type(s) a route is reachable by. */
export const RequireAccountType = (...types: AccountType[]) => SetMetadata(REQUIRED_ACCOUNT_TYPES, types);

export const CurrentPrincipal = createParamDecorator(
  (_data: unknown, ctx: ExecutionContext): Principal => ctx.switchToHttp().getRequest().principal,
);

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(private readonly auth: AuthService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest();
    const header: string | undefined = request.headers['authorization'];
    if (!header?.startsWith('Bearer ')) {
      throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Sign in to continue.', 'سجل الدخول للمتابعة.');
    }

    const { session, ...claims } = await this.auth.verifyAccessToken(header.slice('Bearer '.length).trim());
    request.principal = {
      userId: claims.sub,
      accountType: claims.act,
      sessionId: claims.sid,
      session,
    } satisfies Principal;
    return true;
  }
}

/**
 * Three independent checks, in order: account type, then capability.
 * A valid token for the wrong role never reaches a handler.
 */
@Injectable()
export class CapabilityGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const targets = [context.getHandler(), context.getClass()];
    const principal: Principal | undefined = context.switchToHttp().getRequest().principal;
    if (!principal) {
      throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Sign in to continue.', 'سجل الدخول للمتابعة.');
    }

    const allowedTypes = this.reflector.getAllAndOverride<AccountType[]>(REQUIRED_ACCOUNT_TYPES, targets);
    if (allowedTypes?.length && !allowedTypes.includes(principal.accountType)) {
      throw new ApiError(
        403,
        'ROLE_FORBIDDEN',
        'This area is not available for your account type.',
        'هذا القسم غير متاح لنوع حسابك.',
      );
    }

    const required = this.reflector.getAllAndOverride<string[]>(REQUIRED_CAPS, targets) ?? [];
    const missing = required.filter((cap) => !principal.session.capabilities.includes(cap));
    if (missing.length) {
      throw new ApiError(
        403,
        'FORBIDDEN',
        'Your account does not have access to this action.',
        'حسابك لا يملك صلاحية لهذا الإجراء.',
        { missing },
      );
    }
    return true;
  }
}
