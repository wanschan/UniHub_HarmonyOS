import { router } from '@kit.ArkUI';
import { AuthStore } from '../auth/AuthStore';

/** 开屏页：展示品牌动画后按登录态分流 */
@Entry
@Component
struct Launch {
  @State show: boolean = false;
  @State hint: string = 'Hello';
  private timer: number = -1;

  aboutToAppear(): void {
    setTimeout(() => {
      this.show = true;
    }, 60);
    this.timer = setTimeout(() => {
      const next = AuthStore.isLoggedIn() ? 'pages/Index' : 'pages/Login';
      router.replaceUrl({ url: next }).catch(() => {
      });
    }, 1400);
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer);
  }

  build() {
    Stack() {
      Column() {
        Image($r('app.media.logo_mark'))
          .width(96)
          .height(96)
          .borderRadius(24)
          .objectFit(ImageFit.Cover)

        Text(this.hint)
          .fontSize(13)
          .fontColor('#99FFFFFF')
          .letterSpacing(2)
          .margin({ top: 22 })

        Text('UNIHUB')
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .letterSpacing(6)
          .margin({ top: 6 })
      }
      .justifyContent(FlexAlign.Center)
      .opacity(this.show ? 1 : 0)
      .animation({ duration: 420, curve: Curve.EaseOut })

      Column() {
        Text('CAMPUS · IN ONE HUB')
          .fontSize(10)
          .fontColor('#66FFFFFF')
          .letterSpacing(2)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      .padding({ bottom: 44 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#15161A')
  }
}
