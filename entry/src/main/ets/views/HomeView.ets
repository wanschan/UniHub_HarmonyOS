import { scanBarcode, scanCore } from '@kit.ScanKit';
import { HomeGroup, HomeGroups } from '../data/HomeGroups';
import { Plugins } from '../data/Plugins';
import { pal, TINT_BG } from '../common/Theme';
import { go, goWith, toast, todayText } from '../common/Ui';
import { AppCtx } from '../common/AppCtx';
import { ToolVisuals } from '../common/ToolVisuals';

const SEG_LABELS: string[] = ['工具启动', 'NFC前往', '扫码前往'];

/** 首页（对应 Android HomePage）：Today 页头 + 工具启动 / NFC前往 / 扫码前往 + 固定底栏「获取插件」 */
@Component
export struct HomeView {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop @Watch('onTickChange') tick: number = 0;
  @State panel: number = 0;
  @State favorites: string[] = [];
  @State groups: HomeGroup[] = [];
  @State installed: string[] = [];
  @State showEditFav: boolean = false;
  @State editPicked: string[] = [];
  @State catalog: string[] = [];
  onOpenItem: (id: string) => void = (id: string): void => {};

  aboutToAppear(): void {
    this.reload();
  }

  onTickChange(): void {
    this.reload();
  }

  private reload(): void {
    Plugins.syncRemote();
    this.favorites = HomeGroups.favorites();
    this.groups = HomeGroups.groups();
    this.installed = Plugins.installed();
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

  private ink4(): string {
    return pal(this.isDark).ink4;
  }

  private cardBg(): string {
    return this.isDark ? pal(true).card : '#FFFFFF';
  }

  private accentRes(): Resource {
    return this.isDark ? $r('app.media.ic_ai_sparkle_dark') : $r('app.media.ic_ai_sparkle_accent');
  }

  private pairs(items: string[]): string[][] {
    const out: string[][] = [];
    for (let i = 0; i < items.length; i += 2) {
      const row: string[] = [items[i]];
      if (i + 1 < items.length) {
        row.push(items[i + 1]);
      }
      out.push(row);
    }
    return out;
  }

  private toggleFavorite(id: string): void {
    const cur = HomeGroups.favorites();
    const idx = cur.indexOf(id);
    if (idx >= 0) {
      cur.splice(idx, 1);
      HomeGroups.saveFavorites(cur);
      toast('已从常用移除「' + ToolVisuals.title(id) + '」');
    } else {
      if (cur.indexOf(id) < 0) {
        cur.push(id);
      }
      HomeGroups.saveFavorites(cur);
      toast('已设为常用');
    }
    this.reload();
  }

  private openEditFavorites(): void {
    this.catalog = HomeGroups.selectableCatalog();
    this.editPicked = HomeGroups.favorites();
    this.showEditFav = true;
  }

  private togglePick(id: string): void {
    const next: string[] = [];
    let found = false;
    for (let i = 0; i < this.editPicked.length; i++) {
      if (this.editPicked[i] === id) {
        found = true;
      } else {
        next.push(this.editPicked[i]);
      }
    }
    if (!found) {
      next.push(id);
    }
    this.editPicked = next;
  }

  private finishEditFavorites(): void {
    const picked: string[] = [];
    for (let i = 0; i < this.catalog.length; i++) {
      const id = this.catalog[i];
      if (this.editPicked.indexOf(id) >= 0) {
        picked.push(id);
      }
    }
    const cat = Plugins.catalog();
    for (let i = 0; i < picked.length; i++) {
      const id = picked[i];
      if (cat.has(id) && !Plugins.isInstalled(id)) {
        Plugins.install(id);
      }
    }
    HomeGroups.saveFavorites(picked);
    this.reload();
    this.showEditFav = false;
    toast(picked.length === 0 ? '常用已清空' : '已更新常用');
  }

  private async startScan(): Promise<void> {
    const ctx = AppCtx.get();
    if (ctx === null) {
      toast('扫码不可用');
      return;
    }
    try {
      const opts: scanBarcode.ScanOptions = {
        scanTypes: [scanCore.ScanType.ALL]
      };
      const res = await scanBarcode.startScanForResult(ctx, opts);
      const value = res.originalValue.trim();
      if (value.length === 0) {
        toast('未识别到内容');
        return;
      }
      if (value.startsWith('http://') || value.startsWith('https://')) {
        goWith('pages/Browser', { 'url': value });
      } else {
        toast(value.length > 80 ? value.substring(0, 80) : value);
      }
    } catch (e) {
      const err = e as Error;
      toast('扫码取消或失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
  }

  // ------------------------------------------------------------ 页头

  @Builder
  head() {
    Row() {
      Column() {
        Text('Today')
          .fontSize(30)
          .fontColor(this.ink())
          .letterSpacing(-0.6)
        Text(todayText())
          .fontFamily('monospace')
          .fontSize(16)
          .letterSpacing(1.1)
          .fontColor(this.ink2())
          .margin({ top: 10 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // AI 助手入口：圆形玻璃底 + 星芒
      Stack() {
        Image(this.accentRes())
          .width(22)
          .height(22)
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .backgroundColor(this.cardBg())
      .border({ width: 1, color: this.isDark ? pal(true).hairline2 : pal(false).hairline })
      .offset({ y: -12 })
      .onClick(() => {
        go('pages/AiAssistant');
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: 20, right: 20, top: 56 })
  }

  // ------------------------------------------------------------ 分段标题

  @Builder
  segRow() {
    Row() {
      ForEach(SEG_LABELS, (label: string, index: number) => {
        Text(label)
          .fontSize(16)
          .maxLines(1)
          .fontWeight(this.panel === index ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.panel === index ? this.ink() : this.ink4())
          .padding({ bottom: 8 })
          .margin({ right: index < SEG_LABELS.length - 1 ? 22 : 0 })
          .border({
            width: { bottom: this.panel === index ? 2 : 0 },
            color: this.ink()
          })
          .onClick(() => {
            this.panel = index;
          })
      }, (label: string, index: number) => label + '-' + index)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ top: 16 })
  }

  // ------------------------------------------------------------ 工具启动面板

  @Builder
  groupHeader(title: string, editable: boolean, topGap: number) {
    Row() {
      Text(title)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.ink())
        .layoutWeight(1)

      if (editable) {
        Text('编辑')
          .fontSize(12)
          .fontColor(this.ink4())
          .padding({ left: 10, top: 4, bottom: 4 })
          .onClick(() => {
            this.openEditFavorites();
          })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: topGap, bottom: 10 })
  }

  @Builder
  itemCard(id: string, col: number) {
    Row() {
      Stack() {
        Image(ToolVisuals.icon(id, ToolVisuals.tint(id)))
          .width(24)
          .height(24)
      }
      .width(38)
      .height(38)
      .borderRadius(9)
      .backgroundColor(TINT_BG[ToolVisuals.tint(id)])

      Text(ToolVisuals.title(id))
        .fontSize(16)
        .fontColor(this.ink())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 10 })
        .layoutWeight(1)
    }
    .alignItems(VerticalAlign.Center)
    .padding(12)
    .borderRadius(16)
    .backgroundColor(this.cardBg())
    .border({ width: this.isDark ? 1 : 0, color: pal(true).hairline2 })
    .layoutWeight(1)
    .margin(col === 0 ? { right: 6 } : { left: 6 })
    .onClick(() => {
      this.onOpenItem(id);
    })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.toggleFavorite(id);
        })
    )
  }

  @Builder
  itemsGrid(items: string[]) {
    Column() {
      ForEach(this.pairs(items), (row: string[], rIdx: number) => {
        Row() {
          ForEach(row, (id: string, cIdx: number) => {
            this.itemCard(id, cIdx)
          }, (id: string, cIdx: number) => id + '-' + cIdx)
          if (row.length === 1) {
            Blank()
              .layoutWeight(1)
              .margin({ left: 6 })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .margin({ top: rIdx > 0 ? 10 : 0 })
      }, (row: string[], rIdx: number) => 'r' + rIdx + '-' + row.join('|'))
    }
    .width('100%')
  }

  @Builder
  toolsPanel() {
    Column() {
      // 常用
      this.groupHeader('常用', true, 0)
      if (this.favorites.length === 0) {
        Text('常用为空 · 长按下方功能或插件可设为常用')
          .fontSize(13)
          .fontColor(this.ink4())
          .width('100%')
          .padding({ top: 2, bottom: 6 })
      } else {
        this.itemsGrid(this.favorites)
      }

      // 其余组
      ForEach(this.groups, (g: HomeGroup) => {
        if (g.items.length > 0) {
          this.groupHeader(g.title, false, 24)
          this.itemsGrid(g.items)
        }
      }, (g: HomeGroup) => g.id + '-' + g.title + '-' + g.items.join('|'))

      // 已安装插件
      if (this.installed.length > 0) {
        this.groupHeader('插件', false, 24)
        this.itemsGrid(this.installed)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // ------------------------------------------------------------ NFC 面板

  @Builder
  nfcPanel() {
    Column() {
      Stack() {
        Image($r('app.media.ic_nfc'))
          .width(26)
          .height(26)
      }
      .width(64)
      .height(64)
      .borderRadius(32)
      .backgroundColor(this.isDark ? pal(true).card2 : '#FFFFFF')

      Text('靠近读卡器即可通行')
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.ink())
        .margin({ top: 16 })

      Text('保持屏幕点亮，将手机背面贴近校园终端')
        .fontFamily('monospace')
        .fontSize(13)
        .letterSpacing(0.26)
        .fontColor(pal(this.isDark).ink3)
        .lineHeight(21)
        .margin({ top: 6 })
        .width('100%')

      Text('功能逐步开放')
        .fontSize(13)
        .fontColor(pal(this.isDark).ink3)
        .margin({ top: 16 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(20)
    .borderRadius(18)
    .backgroundColor(pal(this.isDark).card)
  }

  // ------------------------------------------------------------ 扫码面板

  @Builder
  corner(top: boolean, left: boolean) {
    Column()
      .width(40)
      .height(40)
      .border({
        width: {
          left: left ? 3 : 0,
          right: left ? 0 : 3,
          top: top ? 3 : 0,
          bottom: top ? 0 : 3
        },
        color: '#FFFFFF'
      })
  }

  @Builder
  scanPanel() {
    Column() {
      Stack({ alignContent: Alignment.Bottom }) {
        // 取景框四角
        Column() {
          Row() {
            this.corner(true, true)
            Blank()
            this.corner(true, false)
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)

          Blank()

          Row() {
            this.corner(false, true)
            Blank()
            this.corner(false, false)
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
        }
        .width('100%')
        .height('100%')
        .padding(20)

        // 底部提示药丸
        Text('点此开启相机')
          .fontSize(13)
          .fontColor('#FFFFFF')
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .backgroundColor('#99000000')
          .borderRadius(999)
          .margin({ bottom: 18 })
      }
      .width('100%')
      .height(320)
      .borderRadius(20)
      .backgroundColor(pal(this.isDark).card2)
      .clip(true)
      .onClick(() => {
        this.startScan();
      })

      Text('对准场景二维码，自动打开对应服务')
        .fontFamily('monospace')
        .fontSize(13)
        .fontColor(pal(this.isDark).ink3)
        .textAlign(TextAlign.Center)
        .width('100%')
        .margin({ top: 14 })
    }
    .width('100%')
  }

  // ------------------------------------------------------------ 固定底栏

  @Builder
  footerEntry() {
    Row() {
      Stack() {
        Text('＋')
          .fontSize(19)
          .fontColor('#7A3823')
      }
      .width(36)
      .height(36)
      .borderRadius(10)
      .backgroundColor('#FBE2DA')

      Column() {
        Text('获取插件')
          .fontSize(15)
          .fontColor(this.ink())
        Text('插件库 · 社区扩展')
          .fontFamily('monospace')
          .fontSize(10)
          .fontColor(pal(this.isDark).ink4)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      .layoutWeight(1)

      Text('→')
        .fontSize(15)
        .fontColor(pal(this.isDark).ink4)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 13, right: 14, top: 13, bottom: 13 })
    .borderRadius(16)
    .backgroundColor(this.cardBg())
    .border({ width: this.isDark ? 1 : 0, color: pal(true).hairline2 })
    .onClick(() => {
      go('pages/Plugins');
    })
  }

  // ------------------------------------------------------------ 编辑常用弹层

  @Builder
  editFavOverlay() {
    Column() {
      Column() {
        Text('编辑常用')
          .fontSize(19)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .width('100%')
          .margin({ bottom: 12 })

        Scroll() {
          Column() {
            ForEach(this.catalog, (id: string) => {
              Row() {
                Text(ToolVisuals.title(id))
                  .fontSize(15)
                  .fontColor(this.ink())
                  .layoutWeight(1)
                if (this.editPicked.indexOf(id) >= 0) {
                  Text('✓')
                    .fontSize(15)
                    .fontColor(pal(this.isDark).accent)
                }
              }
              .width('100%')
              .height(46)
              .onClick(() => {
                this.togglePick(id);
              })
            }, (id: string) => id)
          }
          .width('100%')
        }
        .height(300)
        .scrollBar(BarState.Off)

        Row() {
          Text('取消')
            .fontSize(14)
            .fontColor(this.ink2())
            .textAlign(TextAlign.Center)
            .height(44)
            .layoutWeight(1)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(12)
            .onClick(() => {
              this.showEditFav = false;
            })
          Text('完成')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(pal(this.isDark).onInk)
            .textAlign(TextAlign.Center)
            .height(44)
            .layoutWeight(1)
            .backgroundColor(this.ink())
            .borderRadius(12)
            .margin({ left: 10 })
            .onClick(() => {
              this.finishEditFavorites();
            })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .width('86%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(pal(this.isDark).bg)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#80000000')
    .onClick(() => {
      this.showEditFav = false;
    })
  }

  build() {
    Stack() {
      Column() {
        // 固定页头
        this.head()

        // 可滚动纸面
        Scroll() {
          Column() {
            this.segRow()

            if (this.panel === 0) {
              Column() {
                this.toolsPanel()
              }
              .width('100%')
              .margin({ top: 18 })
            } else if (this.panel === 1) {
              Column() {
                this.nfcPanel()
              }
              .width('100%')
              .margin({ top: 18 })
            } else {
              Column() {
                this.scanPanel()
              }
              .width('100%')
              .margin({ top: 18 })
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 20, right: 20, top: 8, bottom: 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)

        // 固定底栏：获取插件（让开悬浮导航条）
        Column() {
          this.footerEntry()
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 82 })
      }
      .width('100%')
      .height('100%')

      if (this.showEditFav) {
        this.editFavOverlay()
      }
    }
    .width('100%')
    .height('100%')
  }
}
