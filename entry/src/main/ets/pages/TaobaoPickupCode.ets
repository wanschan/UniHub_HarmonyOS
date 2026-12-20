import { router } from '@kit.ArkUI';
import { PageHeader } from '../views/PageHeader';
import { webview } from '@kit.ArkWeb';
import { pal } from '../common/Theme';
import { back } from '../common/Ui';

const DEFAULT_URL: string = 'https://pages-fast.m.taobao.com/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/identity-code';

/** 淘宝取件码（对应 Android TaobaoPickupCodeActivity）：WebView 打开淘宝校园驿站取件码页 */
@Entry
@Component
struct TaobaoPickupCode {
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
      PageHeader({ title: '淘宝取件码', subtitle: '', compact: true })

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
