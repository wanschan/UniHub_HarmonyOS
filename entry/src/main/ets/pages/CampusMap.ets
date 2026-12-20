import { webview } from '@kit.ArkWeb';
import { PageHeader } from '../views/PageHeader';
import { pal } from '../common/Theme';
import { back } from '../common/Ui';

/** 实景地图（对应 Android CampusMapActivity）：加载 rawfile/map/campus.html 离线 3D 校园 */
@Entry
@Component
struct CampusMap {
  @StorageProp('isDark') isDark: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();

  build() {
    Column() {
      PageHeader({ title: '实景地图', subtitle: '离线 3D 校园', compact: true })

      Web({ src: 'resource://rawfile/map/campus.html', controller: this.controller })
        .width('100%')
        .layoutWeight(1)
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .fileAccess(true)
        .mixedMode(MixedMode.All)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
