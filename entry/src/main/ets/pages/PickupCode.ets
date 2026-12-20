import { router } from '@kit.ArkUI';
import { PageHeader } from '../views/PageHeader';
import { webview } from '@kit.ArkWeb';
import { pal } from '../common/Theme';
import { back } from '../common/Ui';

const DEFAULT_URL: string = 'https://mobile.yangkeduo.com/psnl_goods_help.html?_t_module_name=assistant_pickup';

/** 多多取件码（对应 Android PickupCodeActivity）：WebView 打开拼多多取件码页 */
@Entry
@Component
struct PickupCode {
  @StorageProp('isDark') isDark: boolean = false;
  @State pageUrl: string = DEFAULT_URL;
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    try {
      const p = router.getParams() as Record<string, Object>;
      if (p !== undefined && p !== null) {
        const u = p['url'];
        if (typeof u === 'string' && (u as string).length > 0) {
          this.pageUrl = u as string;
        }
      }
    } catch (err) {
    }
  }

  build() {
    Column() {
      PageHeader({ title: '多多取件码', subtitle: '', compact: true })

      Web({ src: this.pageUrl, controller: this.controller })
        .width('100%')
        .layoutWeight(1)
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .mixedMode(MixedMode.All)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
