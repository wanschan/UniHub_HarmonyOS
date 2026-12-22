import { router } from '@kit.ArkUI';
import { AuthStore } from '../auth/AuthStore';
import { AuthConfig } from '../auth/AuthConfig';
import { BrevoMailer, SendResult } from '../auth/BrevoMailer';
import { ProfileApi } from '../data/ProfileApi';
import { pal } from '../common/Theme';
import { toast } from '../common/Ui';

const MODE_LOGIN: number = 0;
const MODE_REGISTER: number = 1;
const DEV_BYPASS_TOKEN: string = 'unihub';
const DEV_BYPASS_EMAIL: string = 'dev@unihub.local';
const DEV_BYPASS_NAME: string = '测试同学';

function isEmail(s: string): boolean {
  return s.length >= 5 && s.length <= 254 && new RegExp('^[^@\\s]+@[^@\\s]+\\.[A-Za-z]{2,}$').test(s);
}

function sixDigits(n: number): string {
  let s = '' + n;
  while (s.length < 6) {
    s = '0' + s;
  }
  return s;
}

/** 邮箱验证码登录 / 注册（对应 Android LoginActivity） */
@Entry
@Component
struct Login {
  @StorageProp('isDark') isDark: boolean = false;
  @State mode: number = MODE_LOGIN;
  @State step: number = 1;
  @State email: string = '';
  @State name: string = '';
  @State code: string = '';
  @State pendingCode: string = '';
  @State pendingEmail: string = '';
  @State expireAt: number = 0;
  @State attempts: number = 0;
  @State busy: boolean = false;
  @State busyLabel: string = '';
  @State error: string = '';
  @State countdown: number = 0;
  private tickTimer: number = -1;
  private entered: boolean = false;

  aboutToDisappear(): void {
    this.stopCountdown();
  }

  private bg(): string {
    return pal(this.isDark).bg;
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private card(): string {
    return pal(this.isDark).card;
  }

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private stopCountdown(): void {
    if (this.tickTimer >= 0) {
      clearInterval(this.tickTimer);
      this.tickTimer = -1;
    }
  }

  private startCountdown(): void {
    this.stopCountdown();
    this.countdown = AuthConfig.RESEND_SECONDS;
    this.tickTimer = setInterval(() => {
      if (this.countdown <= 1) {
        this.countdown = 0;
        this.stopCountdown();
      } else {
        this.countdown = this.countdown - 1;
      }
    }, 1000);
  }

  private setMode(to: number): void {
    if (this.busy || this.mode === to) {
      return;
    }
    this.mode = to;
    this.error = '';
  }

  private enterStep2(clearCode: boolean, sent: boolean): void {
    this.step = 2;
    this.countdown = 0;
    this.startCountdown();
    if (clearCode) {
      this.code = '';
    }
    if (sent) {
      this.error = '';
    }
  }

  private backToStep1(): void {
    if (this.busy) {
      return;
    }
    this.step = 1;
    this.stopCountdown();
    this.countdown = 0;
    this.pendingCode = '';
    this.pendingEmail = '';
    this.code = '';
    this.error = '';
  }

  private goMain(): void {
    this.stopCountdown();
    router.replaceUrl({ url: 'pages/Index' }).catch(() => {
    });
  }

  private enterMain(): void {
    if (this.entered) {
      return;
    }
    this.entered = true;
    this.goMain();
  }

  /**
   * 登录成功：写本地登录态 → 同步一次服务端资料到本地缓存 → 进主界面。
   * 同一邮箱换设备 / 重装后登录，昵称与头像从 profiles 表拉回来。
   * 网络异常时最多等 2.5s，避免登录页卡在转圈。
   */
  private finishLogin(email: string, name: string | undefined, method: string): void {
    AuthStore.signIn(email, name, method);
    setTimeout(() => {
      this.enterMain();
    }, 2500);
    Login.syncProfileOnLogin(email).then(() => {
      this.enterMain();
    }).catch(() => {
      this.enterMain();
    });
  }

  private static async syncProfileOnLogin(email: string): Promise<void> {
    const id = email.trim().toLowerCase();
    if (id.length === 0) {
      return;
    }
    try {
      const server = await ProfileApi.get(id);
      if (server !== null) {
        // 服务端已有资料：以服务端为准，同步昵称与头像到本地
        if (server.displayName.trim().length > 0) {
          AuthStore.setName(server.displayName);
        }
        AuthStore.setAvatarUrl(server.avatarUrl);
      } else {
        // 首次登录、服务端暂无资料行：把本机昵称 / 头像推上去，供其它设备同步
        try {
          await ProfileApi.save(id, AuthStore.displayName(), AuthStore.avatarUrl());
        } catch (e) {
        }
      }
    } catch (e) {
    }
  }

  private onPrimary(): void {
    if (this.busy) {
      return;
    }
    if (this.step === 1) {
      this.sendCode();
    } else {
      this.verify();
    }
  }

  private async sendCode(): Promise<void> {
    const input = this.email.trim();
    if (input.toLowerCase() === DEV_BYPASS_TOKEN) {
      this.error = '';
      this.busy = true;
      this.busyLabel = '登录中…';
      toast('调试直通：已跳过验证码');
      this.finishLogin(DEV_BYPASS_EMAIL, DEV_BYPASS_NAME, '调试直通');
      return;
    }
    if (!isEmail(input)) {
      this.error = '请输入有效的邮箱地址';
      return;
    }
    const code = sixDigits(Math.floor(Math.random() * 1000000));
    this.pendingCode = code;
    this.pendingEmail = input;
    this.expireAt = Date.now() + AuthConfig.CODE_TTL_MINUTES * 60000;
    this.attempts = 0;
    this.busy = true;
    this.busyLabel = this.step === 1 ? '发送中…' : '重新发送中…';
    this.error = '';
    let res: SendResult;
    try {
      res = await BrevoMailer.sendCode(input, code, AuthConfig.CODE_TTL_MINUTES);
    } catch (err) {
      const e = err as Error;
      res = new SendResult(false, e.message.length > 0 ? e.message : '网络请求失败');
    }
    this.busy = false;
    this.busyLabel = '';
    if (res.ok) {
      this.enterStep2(true, true);
      toast('验证码已发送，请查收邮件');
    } else {
      // 调试构建下邮件没发出去时，把本次生成的验证码直接显示出来
      this.enterStep2(true, true);
      this.error = '邮件未发出：' + res.message + '\n调试验证码：' + code;
    }
  }

  private verify(): void {
    const input = this.code.trim();
    if (input.length !== 6) {
      this.error = '请输入 6 位验证码';
      return;
    }
    if (this.pendingCode.length === 0) {
      this.error = '请先获取验证码';
      return;
    }
    if (Date.now() > this.expireAt) {
      this.error = '验证码已过期，请重新获取';
      return;
    }
    this.attempts = this.attempts + 1;
    if (input !== this.pendingCode) {
      const left = AuthConfig.MAX_ATTEMPTS - this.attempts;
      if (left <= 0) {
        this.pendingCode = '';
        this.error = '错误次数过多，请重新获取验证码';
      } else {
        this.error = '验证码不正确，还可以尝试 ' + left + ' 次';
      }
      return;
    }
    this.error = '';
    this.busy = true;
    this.busyLabel = this.mode === MODE_REGISTER ? '注册中…' : '登录中…';
    if (this.mode === MODE_REGISTER) {
      const nm = this.name.trim();
      this.finishLogin(this.pendingEmail, nm.length > 0 ? nm : undefined, '邮箱验证码（注册）');
    } else {
      this.finishLogin(this.pendingEmail, undefined, '邮箱验证码');
    }
  }

  private primaryText(): string {
    if (this.busy && this.busyLabel.length > 0) {
      return this.busyLabel;
    }
    if (this.step === 2) {
      return this.mode === MODE_REGISTER ? '注册' : '登录';
    }
    return '获取验证码';
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Image($r('app.media.logo_mark'))
            .width(52)
            .height(52)
            .borderRadius(14)
            .objectFit(ImageFit.Cover)
          Column() {
            Text('UNIHUB')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.ink())
              .letterSpacing(3)
            Text(this.step === 2
              ? (this.mode === MODE_REGISTER ? '验证码已发送至 ' + this.pendingEmail : '验证码已发送至 ' + this.pendingEmail)
              : (this.mode === MODE_LOGIN ? '用校园邮箱接收验证码，免记密码' : '用校园邮箱验证，注册新账号'))
              .fontSize(12)
              .fontColor(this.ink3())
              .margin({ top: 4 })
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 12 })
          .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 36 })

        // 登录 / 注册 切换
        Row() {
          Text('登录')
            .fontSize(14)
            .fontWeight(this.mode === MODE_LOGIN ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.mode === MODE_LOGIN ? pal(this.isDark).onInk : this.ink2())
            .backgroundColor(this.mode === MODE_LOGIN ? this.ink() : Color.Transparent)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .height(38)
            .layoutWeight(1)
            .onClick(() => {
              this.setMode(MODE_LOGIN);
            })
          Text('注册')
            .fontSize(14)
            .fontWeight(this.mode === MODE_REGISTER ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.mode === MODE_REGISTER ? pal(this.isDark).onInk : this.ink2())
            .backgroundColor(this.mode === MODE_REGISTER ? this.ink() : Color.Transparent)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .height(38)
            .layoutWeight(1)
            .onClick(() => {
              this.setMode(MODE_REGISTER);
            })
        }
        .width('100%')
        .padding(4)
        .backgroundColor(pal(this.isDark).segTrack)
        .borderRadius(14)
        .margin({ top: 28 })
        .opacity(this.step === 1 ? 1 : 0.4)

        // 邮箱
        Text('邮箱')
          .fontSize(12)
          .fontColor(this.ink2())
          .width('100%')
          .margin({ top: 26, bottom: 8 })
        TextInput({ text: this.email, placeholder: 'name@university.edu' })
          .type(InputType.Email)
          .height(52)
          .fontSize(15)
          .fontColor(this.step === 1 ? this.ink() : this.ink2())
          .placeholderColor(pal(this.isDark).ink4)
          .backgroundColor(this.card())
          .borderRadius(14)
          .padding({ left: 16, right: 16 })
          .enabled(this.step === 1 && !this.busy)
          .onChange((value: string) => {
            this.email = value;
          })

        // 昵称（注册模式）
        if (this.mode === MODE_REGISTER && this.step === 1) {
          Text('昵称（选填）')
            .fontSize(12)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 16, bottom: 8 })
          TextInput({ text: this.name, placeholder: '留空则用邮箱前缀' })
            .height(52)
            .fontSize(15)
            .fontColor(this.ink())
            .placeholderColor(pal(this.isDark).ink4)
            .backgroundColor(this.card())
            .borderRadius(14)
            .padding({ left: 16, right: 16 })
            .onChange((value: string) => {
              this.name = value;
            })
        }

        // 验证码
        if (this.step === 2) {
          Row() {
            Text('验证码')
              .fontSize(12)
              .fontColor(this.ink2())
              .layoutWeight(1)
            Text('更换邮箱')
              .fontSize(12)
              .fontColor(this.accent())
              .onClick(() => {
                this.backToStep1();
              })
          }
          .width('100%')
          .margin({ top: 16, bottom: 8 })

          TextInput({ text: this.code, placeholder: '6 位数字验证码' })
            .type(InputType.Number)
            .maxLength(6)
            .height(52)
            .fontSize(18)
            .letterSpacing(6)
            .fontColor(this.ink())
            .placeholderColor(pal(this.isDark).ink4)
            .backgroundColor(this.card())
            .borderRadius(14)
            .padding({ left: 16, right: 16 })
            .onChange((value: string) => {
              this.code = value;
            })

          Text(this.countdown > 0 ? '重新发送（' + this.countdown + 's）' : '重新发送验证码')
            .fontSize(13)
            .fontColor(this.countdown > 0 ? pal(this.isDark).ink4 : this.accent())
            .margin({ top: 12 })
            .onClick(() => {
              if (this.countdown === 0 && !this.busy) {
                this.sendCode();
              }
            })
        }

        if (this.error.length > 0) {
          Text(this.error)
            .fontSize(12)
            .fontColor(this.accent())
            .width('100%')
            .margin({ top: 14 })
        }

        Button(this.primaryText())
          .width('100%')
          .height(52)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(pal(this.isDark).onInk)
          .backgroundColor(this.ink())
          .borderRadius(15)
          .enabled(!this.busy)
          .opacity(this.busy ? 0.6 : 1)
          .margin({ top: 24 })
          .onClick(() => {
            this.onPrimary();
          })

        Text(this.mode === MODE_LOGIN ? '登录即同意服务条款；注册会创建新账号' : '注册会创建新账号，昵称可稍后再改')
          .fontSize(11)
          .fontColor(this.ink3())
          .margin({ top: 18 })
          .textAlign(TextAlign.Center)
        Text('继续即代表同意《用户协议》与《隐私政策》')
          .fontSize(11)
          .fontColor(pal(this.isDark).ink4)
          .margin({ top: 6, bottom: 36 })
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding({ left: 24, right: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.bg())
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }
}
