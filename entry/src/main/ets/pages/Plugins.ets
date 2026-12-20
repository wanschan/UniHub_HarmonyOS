import { PluginMeta, PluginRepo } from '../data/PluginRepo';
import { PageHeader } from '../views/PageHeader';
import { Plugins } from '../data/Plugins';
import { pal } from '../common/Theme';
import { back, confirmDialog, toast } from '../common/Ui';

/** 插件库（对应 Android PluginsActivity 的原生实现：从远端 manifest 拉列表，按需下载） */
@Entry
@Component
struct PluginsPage {
  @StorageProp('isDark') isDark: boolean = false;
  @State metas: PluginMeta[] = [];
  @State loading: boolean = false;
  @State err: string = '';
  @State busyId: string = '';
  @State tick: number = 0;

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    if (this.loading) {
      return;
    }
    this.loading = true;
    this.err = '';
    try {
      this.metas = await PluginRepo.fetchManifest();
    } catch (e) {
      const er = e as Error;
      this.err = er.message;
    }
    this.loading = false;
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

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private installedCount(): number {
    let n = 0;
    for (let i = 0; i < this.metas.length; i++) {
      if (Plugins.isInstalled(this.metas[i].id)) {
        n++;
      }
    }
    return n;
  }

  private buttonLabel(m: PluginMeta): string {
    const ver = PluginRepo.installedVersion(m.id);
    if (Plugins.isInstalled(m.id)) {
      if (ver > 0 && ver < m.version) {
        return '更新';
      }
      return '已获取';
    }
    return '获取';
  }

  private canUpdate(m: PluginMeta): boolean {
    const ver = PluginRepo.installedVersion(m.id);
    return ver > 0 && ver < m.version;
  }

  private async onAction(m: PluginMeta): Promise<void> {
    if (this.busyId.length > 0) {
      return;
    }
    try {
      if (!Plugins.isInstalled(m.id)) {
        this.busyId = m.id;
        await PluginRepo.download(m);
        Plugins.registerRemote(m);
        Plugins.install(m.id);
        toast('已获取「' + m.name + '」');
      } else if (this.canUpdate(m)) {
        this.busyId = m.id;
        await PluginRepo.download(m);
        Plugins.registerRemote(m);
        toast('已更新「' + m.name + '」');
      } else {
        toast('「' + m.name + '」已在首页「插件」分组里，长按可卸载');
      }
      this.tick = this.tick + 1;
    } catch (e) {
      const er = e as Error;
      toast('失败：' + er.message);
    }
    this.busyId = '';
  }

  private async askUninstall(m: PluginMeta): Promise<void> {
    if (!Plugins.isInstalled(m.id)) {
      return;
    }
    const ok = await confirmDialog('卸载插件', '卸载「' + m.name + '」会删除已下载的插件文件。');
    if (!ok) {
      return;
    }
    Plugins.uninstall(m.id);
    this.tick = this.tick + 1;
    toast('已卸载「' + m.name + '」');
  }

  build() {
    Scroll() {
      Column() {
        PageHeader({
          title: '插件库',
          subtitle: '社区扩展 · 按需下载 · 已获取 ' + this.installedCount() + ' 个',
          actionText: '刷新',
          onAction: () => {
            this.load();
          }
        })

        if (this.loading) {
          Text('正在加载插件列表…')
            .fontSize(12)
            .fontColor(this.ink3())
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 30 })
        } else if (this.err.length > 0) {
          Column() {
            Text('插件列表加载失败')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.ink())
            Text(this.err)
              .fontSize(11)
              .fontColor(this.ink3())
              .margin({ top: 6 })
              .textAlign(TextAlign.Center)
            Text('重试')
              .fontSize(12)
              .fontColor(this.accent())
              .margin({ top: 12 })
              .onClick(() => {
                this.load();
              })
          }
          .width('100%')
          .padding({ top: 30, bottom: 30 })
        } else if (this.metas.length === 0) {
          Text('插件仓库暂时没有可用插件')
            .fontSize(12)
            .fontColor(this.ink3())
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 30 })
        } else {
          ForEach(this.metas, (m: PluginMeta) => {
            Row() {
              Stack() {
                Text(m.name.length > 0 ? m.name.substring(0, 1) : '·')
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.ink())
              }
              .width(46)
              .height(46)
              .borderRadius(14)
              .backgroundColor(pal(this.isDark).card)

              Column() {
                Row() {
                  Text(m.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.ink())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  Text('v' + m.version)
                    .fontSize(10.5)
                    .fontColor(this.ink3())
                }
                .width('100%')

                Text(m.desc)
                  .fontSize(11.5)
                  .fontColor(this.ink2())
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 4 })
                Text(m.cat + ' · ' + m.dev + (m.date.length > 0 ? ' · ' + m.date : ''))
                  .fontSize(10.5)
                  .fontColor(this.ink3())
                  .margin({ top: 5 })
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 12 })
              .layoutWeight(1)

              Text(this.busyId === m.id ? '…' : this.buttonLabel(m))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.buttonLabel(m) === '已获取' && !this.canUpdate(m)
                  ? this.ink3() : pal(this.isDark).onInk)
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .backgroundColor(this.buttonLabel(m) === '已获取' && !this.canUpdate(m)
                  ? pal(this.isDark).card : this.ink())
                .borderRadius(11)
                .margin({ left: 8 })
                .onClick(() => {
                  this.onAction(m);
                })
            }
            .width('100%')
            .padding(14)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(16)
            .margin({ top: 10 })
            .gesture(
              LongPressGesture({ repeat: false })
                .onAction(() => {
                  this.askUninstall(m);
                })
            )
          }, (m: PluginMeta) => this.tick + '-' + m.id + '-' + m.version)
        }

        Text('插件内容从在线仓库下载到本机，点击首页「插件」分组里的卡片打开。')
          .fontSize(11)
          .fontColor(this.ink3())
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 18, bottom: 30 })
      }
      .width('100%')
      .padding({ left: 18, right: 18 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }
}
