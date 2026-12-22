import { router } from '@kit.ArkUI';
import { picker, fileUri } from '@kit.CoreFileKit';
import { Want, wantConstant } from '@kit.AbilityKit';
import { AuthStore } from '../auth/AuthStore';
import { LIBRARY_CATEGORIES, LibraryItem, LibraryStore } from '../data/LibraryStore';
import { pal, TINT_BG, TINT_FG } from '../common/Theme';
import { AppCtx } from '../common/AppCtx';
import { PageHeader } from '../views/PageHeader';
import { confirmDialog, goWith, toast } from '../common/Ui';

const SHEET_NONE: number = 0;
const SHEET_UPLOAD: number = 1;
const SHEET_DETAIL: number = 2;

/**
 * 资料库（内置插件）：12 个学科门类，同学可上传资料。
 * 页面结构：固定页头（右上角「上传」）+ 门类筛选条 + 资料卡片列表 + 上传/详情底部弹层。
 */
@Entry
@Component
struct Library {
  @StorageProp('isDark') isDark: boolean = false;
  @State category: string = '全部';
  @State items: LibraryItem[] = [];
  @State sheet: number = SHEET_NONE;
  @State detail: LibraryItem | null = null;
  @State upCategory: string = LIBRARY_CATEGORIES[0];
  @State upTitle: string = '';
  @State upDesc: string = '';
  @State upUri: string = '';
  @State upName: string = '';
  @State upSize: number = 0;
  @State busy: boolean = false;

  aboutToAppear(): void {
    this.reload();
    // 从圈子动态点「资料库关联资料」跳进来时带 openId，直接打开对应资料详情
    try {
      const params = router.getParams() as Record<string, Object>;
      if (params !== undefined && params !== null && params['openId'] !== undefined) {
        const id = params['openId'] as string;
        const item = LibraryStore.find(id);
        if (item !== null) {
          this.openDetail(item);
        } else {
          this.openById(id);
        }
      }
    } catch (e) {
    }
  }

  onPageShow(): void {
    this.reload();
  }

  private reload(): void {
    // 先渲染本地缓存（上次同步的结果 + 示例），再拉一次服务端并重绘
    this.items = LibraryStore.list();
    this.refreshRemote();
  }

  /** 同步服务端资料列表；失败静默，保留本地缓存 */
  private async refreshRemote(): Promise<void> {
    try {
      const fresh = await LibraryStore.refresh();
      this.items = fresh;
    } catch (e) {
    }
  }

  /** 别的设备上传的资料本地缓存里没有：拉一次服务端再打开 */
  private async openById(id: string): Promise<void> {
    try {
      const fresh = await LibraryStore.refresh();
      this.items = fresh;
    } catch (e) {
      this.items = LibraryStore.list();
    }
    const found = LibraryStore.find(id);
    if (found !== null) {
      this.openDetail(found);
    } else {
      toast('资料库里没有这份资料');
    }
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

  private cardBg(): string {
    return this.isDark ? pal(true).card : '#FFFFFF';
  }

  private fieldBg(): string {
    return pal(this.isDark).card;
  }

  private allCategories(): string[] {
    const out: string[] = ['全部'];
    for (let i = 0; i < LIBRARY_CATEGORIES.length; i++) {
      out.push(LIBRARY_CATEGORIES[i]);
    }
    return out;
  }

  private visible(): LibraryItem[] {
    if (this.category === '全部') {
      return this.items;
    }
    const out: LibraryItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].category === this.category) {
        out.push(this.items[i]);
      }
    }
    return out;
  }

  private countText(): string {
    const list = this.visible();
    if (this.category === '全部') {
      return '共 ' + list.length + ' 份资料 · 覆盖 12 个学科门类';
    }
    return '「' + this.category + '」· 共 ' + list.length + ' 份资料';
  }

  // ------------------------------------------------------------ 操作

  private openUpload(): void {
    this.upCategory = this.category === '全部' ? LIBRARY_CATEGORIES[0] : this.category;
    this.upTitle = '';
    this.upDesc = '';
    this.upUri = '';
    this.upName = '';
    this.upSize = 0;
    this.busy = false;
    this.sheet = SHEET_UPLOAD;
  }

  private openDetail(item: LibraryItem): void {
    this.detail = item;
    this.sheet = SHEET_DETAIL;
  }

  private closeSheet(): void {
    this.sheet = SHEET_NONE;
    this.detail = null;
  }

  private async pickFile(): Promise<void> {
    const ctx = AppCtx.get();
    if (ctx === null) {
      toast('文件选择不可用');
      return;
    }
    try {
      const opts = new picker.DocumentSelectOptions();
      opts.maxSelectNumber = 1;
      const docPicker = new picker.DocumentViewPicker(ctx);
      const uris = await docPicker.select(opts);
      if (uris === undefined || uris === null || uris.length === 0) {
        return;
      }
      const uri = uris[0];
      const name = LibraryStore.fileNameFromUri(uri);
      this.upUri = uri;
      this.upName = name;
      this.upSize = LibraryStore.sourceSize(uri);
      if (this.upTitle.trim().length === 0 && name.length > 0) {
        const dot = name.lastIndexOf('.');
        this.upTitle = dot > 0 ? name.substring(0, dot) : name;
      }
    } catch (e) {
      const err = e as Error;
      toast('选文件失败：' + (err.message.length > 0 ? err.message : '已取消'));
    }
  }

  private async submitUpload(): Promise<void> {
    if (this.busy) {
      return;
    }
    const title = this.upTitle.trim();
    if (title.length === 0) {
      toast('请填写资料标题');
      return;
    }
    if (this.upUri.length === 0) {
      toast('请选择要上传的文件');
      return;
    }
    this.busy = true;
    try {
      const email = AuthStore.email();
      let uploader = AuthStore.displayName().trim();
      if (uploader.length === 0) {
        uploader = '同学';
      }
      const ownerId = email.length > 0 ? email : 'local';
      await LibraryStore.addUpload(this.upCategory, title, this.upDesc.trim(), this.upUri,
        this.upName.length > 0 ? this.upName : title, uploader, ownerId);
      this.reload();
      if (this.category !== '全部' && this.category !== this.upCategory) {
        this.category = this.upCategory;
      }
      this.sheet = SHEET_NONE;
      toast('已上传到「' + this.upCategory + '」');
    } catch (e) {
      const err = e as Error;
      toast('上传失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
    this.busy = false;
  }

  private async removeDetail(): Promise<void> {
    const item = this.detail;
    if (item === null) {
      return;
    }
    const ok = await confirmDialog('删除资料', '删除「' + item.title + '」会同时删除服务端文件和本机保存的文件。');
    if (!ok) {
      return;
    }
    try {
      const done = await LibraryStore.remove(item.id, AuthStore.email());
      if (done) {
        this.closeSheet();
        this.reload();
        toast('已删除');
      } else {
        toast('只能删除自己上传的资料');
      }
    } catch (e) {
      const err = e as Error;
      toast('删除失败：' + (err.message.length > 0 ? err.message : '网络错误'));
    }
  }

  private own(item: LibraryItem): boolean {
    if (item.sample) {
      return false;
    }
    return item.ownerId.length > 0 && item.ownerId === AuthStore.email();
  }

  private async openFile(item: LibraryItem): Promise<void> {
    if (item.sample) {
      toast('示例资料 · 上传真实文件后可打开');
      return;
    }
    const isPdf = LibraryStore.extOf(item.fileName) === 'PDF';
    const local = LibraryStore.localFile(item);
    if (LibraryStore.hasLocal(item)) {
      if (isPdf) {
        this.launchPdf(item, local);
      } else {
        this.launchFile(item, local);
      }
      return;
    }
    if (item.fileUrl.length === 0) {
      toast('这份资料只保存在上传者的本机，未上传到服务端');
      return;
    }
    if (isPdf) {
      this.launchPdf(item, '');
      return;
    }
    toast('正在下载…');
    try {
      const file = await LibraryStore.download(item);
      this.launchFile(item, file);
    } catch (e) {
      const err = e as Error;
      toast('下载失败：' + (err.message.length > 0 ? err.message : '网络错误'));
    }
  }

  private launchPdf(item: LibraryItem, local: string): void {
    goWith('pages/PdfViewer', {
      'path': local,
      'url': item.fileUrl,
      'title': item.title,
      'fileName': item.fileName
    });
  }

  private launchFile(item: LibraryItem, path: string): void {
    const ctx = AppCtx.get();
    if (ctx === null) {
      toast('无法打开文件');
      return;
    }
    try {
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri: fileUri.getUriFromPath(path),
        type: LibraryStore.mimeOf(item.fileName),
        flags: wantConstant.Flags.FLAG_AUTH_READ_URI_PERMISSION
      };
      ctx.startAbility(want).catch(() => {
        toast('没有找到能打开此文件的应用');
      });
    } catch (e) {
      toast('打开失败');
    }
  }

  // ------------------------------------------------------------ 列表项

  @Builder
  itemCard(item: LibraryItem) {
    Row() {
      Text(LibraryStore.extOf(item.fileName))
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(TINT_FG[LibraryStore.extTint(item.fileName)])
        .textAlign(TextAlign.Center)
        .letterSpacing(0.3)
        .width(46)
        .height(46)
        .borderRadius(12)
        .backgroundColor(TINT_BG[LibraryStore.extTint(item.fileName)])

      Column() {
        Text(item.title)
          .fontSize(14.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .lineHeight(20)
          .width('100%')

        Row() {
          Text(item.category)
            .fontSize(10)
            .fontColor(TINT_FG[LibraryStore.categoryTint(item.category)])
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .backgroundColor(TINT_BG[LibraryStore.categoryTint(item.category)])
            .borderRadius(6)

          Text(item.uploader + ' · ' + LibraryStore.timeText(item.createdAt) + ' · ' +
            LibraryStore.sizeText(item.size))
            .fontSize(10.5)
            .fontColor(this.ink3())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ left: 8 })
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 8 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding(14)
    .backgroundColor(this.cardBg())
    .borderRadius(16)
    .margin({ top: 10 })
    .onClick(() => {
      this.openDetail(item);
    })
  }

  // ------------------------------------------------------------ 底部弹层小件

  @Builder
  sheetHandle() {
    Column()
      .width(40)
      .height(4)
      .borderRadius(4)
      .backgroundColor(this.ink3())
      .margin({ bottom: 16 })
  }

  @Builder
  fieldLabel(text: string, top: number) {
    Text(text)
      .fontFamily('monospace')
      .fontSize(10.5)
      .letterSpacing(1.2)
      .fontColor(this.ink3())
      .width('100%')
      .padding({ top: top, bottom: 9 })
  }

  // ------------------------------------------------------------ 上传弹层

  @Builder
  uploadSheet() {
    Text('上传资料')
      .fontSize(19)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.ink())
      .width('100%')

    Text('选择学科门类并填写资料信息，上传后自动归档到对应分类')
      .fontSize(13)
      .fontColor(this.ink3())
      .lineHeight(20.8)
      .width('100%')
      .padding({ top: 5, bottom: 16 })

    this.fieldLabel('学科门类', 0)
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(LIBRARY_CATEGORIES, (c: string) => {
        Text(c)
          .fontSize(12.5)
          .fontColor(this.upCategory === c ? pal(this.isDark).onInk : this.ink2())
          .padding({ left: 13, right: 13, top: 7, bottom: 7 })
          .backgroundColor(this.upCategory === c ? this.ink() : pal(this.isDark).segTrack)
          .borderRadius(999)
          .margin({ right: 8, bottom: 8 })
          .onClick(() => {
            this.upCategory = c;
          })
      }, (c: string) => 'up-' + c)
    }
    .width('100%')

    this.fieldLabel('资料标题', 10)
    TextInput({ text: this.upTitle, placeholder: '例如：高等数学 期末复习提纲' })
      .width('100%')
      .height(44)
      .fontSize(15)
      .fontColor(this.ink())
      .placeholderColor(this.ink3())
      .backgroundColor(this.fieldBg())
      .borderRadius(12)
      .padding({ left: 12, right: 12 })
      .maxLength(40)
      .onChange((v: string) => {
        this.upTitle = v;
      })

    this.fieldLabel('资料说明（选填）', 16)
    TextArea({ text: this.upDesc, placeholder: '版本、适用课程或使用说明…' })
      .width('100%')
      .height(76)
      .fontSize(14)
      .fontColor(this.ink())
      .placeholderColor(this.ink3())
      .backgroundColor(this.fieldBg())
      .borderRadius(12)
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .onChange((v: string) => {
        this.upDesc = v;
      })

    this.fieldLabel('资料文件', 16)
    Row() {
      Column() {
        Text(this.upName.length > 0 ? this.upName : '还没有选择文件')
          .fontSize(14)
          .fontColor(this.upName.length > 0 ? this.ink() : this.ink3())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (this.upSize > 0) {
          Text(LibraryStore.sizeText(this.upSize))
            .fontFamily('monospace')
            .fontSize(10.5)
            .fontColor(this.ink3())
            .margin({ top: 4 })
            .width('100%')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('选择文件')
        .fontSize(13)
        .fontColor(this.ink())
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .borderRadius(999)
        .border({ width: 1.4, color: this.ink() })
        .margin({ left: 10 })
        .onClick(() => {
          this.pickFile();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding(12)
    .backgroundColor(this.fieldBg())
    .borderRadius(12)

    Text(this.busy ? '上传中…' : '上传到资料库')
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .fontColor(pal(this.isDark).onInk)
      .textAlign(TextAlign.Center)
      .width('100%')
      .padding({ top: 13, bottom: 13 })
      .backgroundColor(this.ink())
      .borderRadius(14)
      .margin({ top: 20 })
      .onClick(() => {
        this.submitUpload();
      })
  }

  // ------------------------------------------------------------ 资料详情弹层

  @Builder
  infoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(13)
        .fontColor(this.ink3())
        .width(72)
      Text(value)
        .fontSize(13)
        .fontColor(this.ink())
        .layoutWeight(1)
        .lineHeight(19)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ top: 8, bottom: 8 })
  }

  @Builder
  detailSheet(item: LibraryItem) {
    Text('资料详情')
      .fontSize(19)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.ink())
      .width('100%')

    Row() {
      Text(LibraryStore.extOf(item.fileName))
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(TINT_FG[LibraryStore.extTint(item.fileName)])
        .textAlign(TextAlign.Center)
        .width(52)
        .height(52)
        .borderRadius(14)
        .backgroundColor(TINT_BG[LibraryStore.extTint(item.fileName)])

      Column() {
        Text(item.title)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .lineHeight(23)
          .width('100%')
        Text(item.fileName)
          .fontFamily('monospace')
          .fontSize(10.5)
          .fontColor(this.ink3())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 5 })
          .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: 16 })

    Column() {
      this.infoRow('学科门类', item.category)
      Divider().strokeWidth(1).color(pal(this.isDark).line)
      this.infoRow('上传者', item.uploader)
      Divider().strokeWidth(1).color(pal(this.isDark).line)
      this.infoRow('上传时间', LibraryStore.timeText(item.createdAt))
      Divider().strokeWidth(1).color(pal(this.isDark).line)
      this.infoRow('文件大小', LibraryStore.sizeText(item.size))
      if (item.desc.length > 0) {
        Divider().strokeWidth(1).color(pal(this.isDark).line)
        this.infoRow('资料说明', item.desc)
      }
      if (item.sample) {
        Divider().strokeWidth(1).color(pal(this.isDark).line)
        this.infoRow('资料类型', '内置示例资料（仅展示，不含真实文件）')
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 4, bottom: 4 })
    .backgroundColor(this.fieldBg())
    .borderRadius(14)
    .margin({ top: 16 })

    if (!item.sample) {
      Text(LibraryStore.extOf(item.fileName) === 'PDF' ? '在应用内阅读 PDF' : '打开文件')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(pal(this.isDark).onInk)
        .textAlign(TextAlign.Center)
        .width('100%')
        .padding({ top: 13, bottom: 13 })
        .backgroundColor(this.ink())
        .borderRadius(14)
        .margin({ top: 18 })
        .onClick(() => {
          this.openFile(item);
        })
    }

    if (this.own(item)) {
      Text('删除这份资料')
        .fontSize(14)
        .fontColor(pal(this.isDark).accent)
        .textAlign(TextAlign.Center)
        .width('100%')
        .padding({ top: 13, bottom: 13 })
        .borderRadius(14)
        .border({ width: 1.4, color: pal(this.isDark).line })
        .margin({ top: 10 })
        .onClick(() => {
          this.removeDetail();
        })
    }
  }

  @Builder
  sheetBody() {
    if (this.sheet === SHEET_UPLOAD) {
      this.uploadSheet()
    } else if (this.sheet === SHEET_DETAIL && this.detail !== null) {
      this.detailSheet(this.detail as LibraryItem)
    }
  }

  @Builder
  bottomSheet() {
    Column() {
      Column() {
        Scroll() {
          Column() {
            this.sheetHandle()
            this.sheetBody()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 20, right: 20, top: 10, bottom: 28 })
        }
        .width('100%')
        .constraintSize({ maxHeight: 640 })
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .backgroundColor(pal(this.isDark).bg)
      .borderRadius({ topLeft: 26, topRight: 26 })
      .clip(true)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .backgroundColor('#66000000')
    .onClick(() => {
      this.closeSheet();
    })
  }

  // ------------------------------------------------------------ 页面

  build() {
    Stack() {
      Column() {
        PageHeader({
          title: '资料库',
          subtitle: '十二大学科门类 · 共 ' + this.items.length + ' 份资料',
          actionText: '上传',
          onAction: () => {
            this.openUpload();
          }
        })

        Scroll() {
          Column() {
            // 学科门类筛选条
            Scroll() {
              Row() {
                ForEach(this.allCategories(), (c: string) => {
                  Text(c)
                    .fontSize(13)
                    .fontWeight(this.category === c ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.category === c ? pal(this.isDark).onInk : this.ink2())
                    .padding({ left: 15, right: 15, top: 8, bottom: 8 })
                    .backgroundColor(this.category === c ? this.ink() : pal(this.isDark).segTrack)
                    .borderRadius(999)
                    .margin({ right: 8 })
                    .onClick(() => {
                      this.category = c;
                    })
                }, (c: string) => 'cat-' + c)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')

            Text(this.countText())
              .fontSize(10.5)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ top: 14, bottom: 2 })

            if (this.visible().length === 0) {
              Column() {
                Text('这个分类还没有资料')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.ink())
                Text('点右上角「上传」，来做第一个分享资料的人')
                  .fontSize(12.5)
                  .fontColor(this.ink3())
                  .margin({ top: 6 })
                Text('上传资料')
                  .fontSize(13)
                  .fontColor(pal(this.isDark).onInk)
                  .padding({ left: 18, right: 18, top: 9, bottom: 9 })
                  .backgroundColor(this.ink())
                  .borderRadius(999)
                  .margin({ top: 16 })
                  .onClick(() => {
                    this.openUpload();
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
              .padding({ top: 36, bottom: 36 })
              .backgroundColor(this.cardBg())
              .borderRadius(18)
              .margin({ top: 10 })
            } else {
              ForEach(this.visible(), (item: LibraryItem) => {
                this.itemCard(item)
              }, (item: LibraryItem) => item.id)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 20, right: 20, top: 6, bottom: 32 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')

      if (this.sheet !== SHEET_NONE) {
        this.bottomSheet()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
