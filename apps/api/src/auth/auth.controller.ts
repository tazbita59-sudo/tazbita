import { Body, Controller, Get, HttpCode, Post, UseGuards } from '@nestjs/common';
import { z } from 'zod';
import { ApiError, ZodPipe } from '../common/api-error';
import {
  activationVerifySchema,
  changePasswordSchema,
  forgotPasswordSchema,
  googleSignInSchema,
  loginSchema,
  refreshSchema,
  registerSchema,
  resendOtpSchema,
  setPasswordSchema,
  verifyOtpSchema,
} from './auth.schemas';
import { AuthService } from './auth.service';
import { CurrentPrincipal, JwtAuthGuard, Principal } from './auth.guard';

@Controller('v1/auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  /** The only self-serve registration in the platform (§2 OPTION 1). */
  @Post('freelancer/register')
  @HttpCode(201)
  register(@Body(new ZodPipe(registerSchema)) body: z.infer<typeof registerSchema>) {
    if (body.confirmPassword !== undefined && body.confirmPassword !== body.password) {
      throw new ApiError(422, 'VALIDATION_FAILED', 'Passwords do not match.', 'كلمتا المرور غير متطابقتين.', {
        confirmPassword: ['Must match password'],
      });
    }
    return this.auth.registerFreelancer(body);
  }

  @Post('register/resend-otp')
  @HttpCode(200)
  resendOtp(@Body(new ZodPipe(resendOtpSchema)) body: z.infer<typeof resendOtpSchema>) {
    return this.auth.resendRegistrationOtp(body.verificationId);
  }

  @Post('register/verify-otp')
  @HttpCode(200)
  verifyOtp(@Body(new ZodPipe(verifyOtpSchema)) body: z.infer<typeof verifyOtpSchema>) {
    return this.auth.verifyRegistrationOtp(body);
  }

  @Post('login')
  @HttpCode(200)
  login(@Body(new ZodPipe(loginSchema)) body: z.infer<typeof loginSchema>) {
    return this.auth.login(body);
  }

  /** Sign in or sign up with Google — the account is linked to its Google email. */
  @Post('google')
  @HttpCode(200)
  google(@Body(new ZodPipe(googleSignInSchema)) body: z.infer<typeof googleSignInSchema>) {
    return this.auth.loginWithGoogle(body);
  }

  @Post('refresh')
  @HttpCode(200)
  refresh(@Body(new ZodPipe(refreshSchema)) body: z.infer<typeof refreshSchema>) {
    return this.auth.refresh(body.refreshToken);
  }

  @UseGuards(JwtAuthGuard)
  @Get('session')
  session(@CurrentPrincipal() principal: Principal) {
    return principal.session;
  }

  @UseGuards(JwtAuthGuard)
  @Post('logout')
  @HttpCode(200)
  logout(@CurrentPrincipal() principal: Principal) {
    this.auth.logout(principal.userId, principal.sessionId);
    return { ok: true };
  }

  @UseGuards(JwtAuthGuard)
  @Post('logout-all')
  @HttpCode(200)
  logoutAll(@CurrentPrincipal() principal: Principal) {
    this.auth.logoutAll(principal.userId);
    return { ok: true };
  }

  @Post('password/forgot')
  @HttpCode(202)
  forgotPassword(@Body(new ZodPipe(forgotPasswordSchema)) body: z.infer<typeof forgotPasswordSchema>) {
    return this.auth.requestPasswordReset(body.identifier);
  }

  @UseGuards(JwtAuthGuard)
  @Post('password/change')
  @HttpCode(200)
  changePassword(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(changePasswordSchema)) body: z.infer<typeof changePasswordSchema>,
  ) {
    return this.auth.changePassword({
      userId: principal.userId,
      sessionId: principal.sessionId,
      currentPassword: body.currentPassword,
      newPassword: body.newPassword,
    });
  }

  @Post('activation/verify')
  @HttpCode(200)
  activationVerify(@Body(new ZodPipe(activationVerifySchema)) body: z.infer<typeof activationVerifySchema>) {
    return this.auth.verifyActivation(body.token);
  }

  @Post('activation/set-password')
  @HttpCode(200)
  activationSetPassword(@Body(new ZodPipe(setPasswordSchema)) body: z.infer<typeof setPasswordSchema>) {
    return this.auth.setPassword(body);
  }
}
