import { Config } from '../common/Config';

/** 登录相关配置（对应 Android AuthConfig，值来自本机 Config） */
export class AuthConfig {
  static readonly BREVO_API_KEY: string = Config.BREVO_API_KEY;
  static readonly SENDER_EMAIL: string = Config.BREVO_SENDER_EMAIL;
  static readonly SENDER_NAME: string = Config.BREVO_SENDER_NAME;
  static readonly CODE_TTL_MINUTES: number = 5;
  static readonly RESEND_SECONDS: number = 60;
  static readonly MAX_ATTEMPTS: number = 5;
  static readonly BREVO_ENDPOINT: string = 'https://api.brevo.com/v3/smtp/email';
}
