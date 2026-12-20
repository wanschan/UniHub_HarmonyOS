import { http } from '@kit.NetworkKit';
import { httpText } from '../common/Http';
import { AuthConfig } from './AuthConfig';

export class SendResult {
  ok: boolean;
  message: string;

  constructor(ok: boolean, message: string) {
    this.ok = ok;
    this.message = message;
  }
}

class BrevoAddress {
  email: string;

  constructor(email: string) {
    this.email = email;
  }
}

class BrevoSender {
  name: string;
  email: string;

  constructor(name: string, email: string) {
    this.name = name;
    this.email = email;
  }
}

class BrevoPayload {
  sender: BrevoSender;
  to: BrevoAddress[];
  subject: string;
  htmlContent: string;

  constructor(sender: BrevoSender, to: BrevoAddress[], subject: string, htmlContent: string) {
    this.sender = sender;
    this.to = to;
    this.subject = subject;
    this.htmlContent = htmlContent;
  }
}

/** 登录验证码邮件（Brevo 事务邮件接口） */
export class BrevoMailer {
  static async sendCode(email: string, code: string, ttlMinutes: number): Promise<SendResult> {
    if (AuthConfig.BREVO_API_KEY.trim().length === 0) {
      return new SendResult(false, '未配置 Brevo API Key');
    }
    const html = '<div style="font-family:sans-serif;padding:24px">' +
      '<h2 style="margin:0 0 12px">UniHub 登录验证码</h2>' +
      '<p style="font-size:32px;letter-spacing:8px;font-weight:700;margin:16px 0">' + code + '</p>' +
      '<p style="color:#666">验证码 ' + ttlMinutes + ' 分钟内有效，请勿转发给他人。</p></div>';
    const payload = new BrevoPayload(
      new BrevoSender(AuthConfig.SENDER_NAME, AuthConfig.SENDER_EMAIL),
      [new BrevoAddress(email)],
      'UniHub 登录验证码 ' + code,
      html
    );
    const body = JSON.stringify(payload);
    const headers: Record<string, string> = {
      'api-key': AuthConfig.BREVO_API_KEY,
      'Content-Type': 'application/json',
      'Accept': 'application/json'
    };
    try {
      const res = await httpText(AuthConfig.BREVO_ENDPOINT, http.RequestMethod.POST, headers, body, 20000);
      if (res.code >= 200 && res.code < 300) {
        return new SendResult(true, '');
      }
      return new SendResult(false, 'Brevo 返回 ' + res.code + ' ' + res.body.substring(0, 120));
    } catch (err) {
      const e = err as Error;
      return new SendResult(false, e.message.length > 0 ? e.message : '网络请求失败');
    }
  }
}
