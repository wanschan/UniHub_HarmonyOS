import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { PluginRepo } from '../data/PluginRepo';
import { Plugins } from '../data/Plugins';
import { pal } from '../common/Theme';
import { back, go, toast } from '../common/Ui';
import { nativePageOf } from '../common/Routes';

/** 网页插件桥接：对应 Android WebPluginActivity.HostBridge */
class PluginHostBridge {
  onClose: () => void = () => {
  };
  onToast: (msg: string) => void = (msg: string) => {
  };
  onOpenNative: (id: string) => string = (id: string): string => 'err:未初始化';

  close(): void {
    this.onClose();
  }

  toast(msg: string): void {
    this.onToast(msg);
  }

  openNative(id: string): string {
    return this.onOpenNative(id);
  }
}

/** 远程网页插件宿主（对应 Android WebPluginActivity）：加载下载到本机的 index.html */
@Entry
@Component
struct WebPlugin {
  @StorageProp('isDark') isDark: boolean = false;
  @State pluginId: string = '';
  @State title: string = '插件';
  @State pageUrl: string = '';
  @State missing: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: PluginHostBridge = new PluginHostBridge();

  aboutToAppear(): void {
    this.bridge.onClose = (): void => {
      back();
    };
    this.bridge.onToast = (msg: string): void => {
      toast(msg);
    };
    this.bridge.onOpenNative = (id: string): string => this.openNative(id);

    let id = '';
    try {
      const p = router.getParams() as Record<string, Object>;
      if (p !== undefined && p !== null) {
        const v = p['id'];
        if (typeof v === 'string') {
          id = v as string;
        }
      }
    } catch (err) {
    }
    this.pluginId = id;
    Plugins.syncRemote();
    this.title = id.length > 0 ? Plugins.nameOf(id) : '插件';
    if (id.length === 0 || !PluginRepo.hasLocal(id)) {
      this.missing = true;
      return;
    }
    this.pageUrl = 'file://' + PluginRepo.pluginFilePath(id);
  }

  private openNative(id: string): string {
    const page = nativePageOf(id);
    if (page.length === 0) {
      return 'err:未知模块';
    }
    try {
      go(page);
      return 'ok';
    } catch (err) {
      const e = err as Error;
      return 'err:' + (e.message.length > 0 ? e.message.substring(0, 80) : '无法打开');
    }
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  build() {
    Column() {
      Row() {
        Text('←')
          .fontSize(17)
          .fontColor(this.ink())
          .textAlign(TextAlign.Center)
          .width(38)
          .height(38)
          .borderRadius(19)
          .border({ width: 1.5, color: pal(this.isDark).line })
          .onClick(() => {
            back();
          })
        Text(this.title)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.ink())
          .layoutWeight(1)
        if (!this.missing && this.pageUrl.length > 0) {
          Text('刷新')
            .fontSize(12)
            .fontColor(pal(this.isDark).accent)
            .onClick(() => {
              try {
                this.controller.refresh();
              } catch (err) {
                toast('刷新失败');
              }
            })
        }
      }
      .width('100%')
      .padding({ left: 8, right: 14, top: 10, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.missing) {
        Column() {
          Text('插件内容尚未下载')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.ink())
          Text('请先在插件库中「获取」这个插件')
            .fontSize(12)
            .fontColor(this.ink3())
            .margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Web({ src: this.pageUrl, controller: this.controller })
          .width('100%')
          .layoutWeight(1)
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(true)
          .mixedMode(MixedMode.All)
          .javaScriptProxy({
            object: this.bridge,
            name: 'UniHubPluginHost',
            methodList: ['close', 'toast', 'openNative'],
            controller: this.controller
          })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
