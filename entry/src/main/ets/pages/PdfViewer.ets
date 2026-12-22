import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { fileUri } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { Want, wantConstant } from '@kit.AbilityKit';
import { pal } from '../common/Theme';
import { AppCtx } from '../common/AppCtx';
import { PageHeader } from '../views/PageHeader';
import { toast } from '../common/Ui';

const VIEWER_URL: string = 'resource://rawfile/pdfjs/viewer.html';
const CHUNK_SIZE: number = 256 * 1024;

/**
 * PDF 查看器本地桥接对象：Web 页里的 pdf.js 通过它分块读取沙箱里的 PDF 文件，
 * 页数 / 当前页 / 加载状态再回调回 ArkTS 页面。
 */
class PdfViewerBridge {
  onSize: () => number = (): number => 0;
  onChunk: (offset: number, length: number) => string = (): string => '';
  onTotal: (count: number) => void = () => {
  };
  onPage: (index: number) => void = () => {
  };
  onReady: () => void = () => {
  };
  onError: (msg: string) => void = () => {
  };

  getSize(): number {
    return this.onSize();
  }

  readChunk(offset: number, length: number): string {
    return this.onChunk(offset, length);
  }

  reportTotal(count: number): void {
    this.onTotal(count);
  }

  reportPage(index: number): void {
    this.onPage(index);
  }

  reportReady(): void {
    this.onReady();
  }

  reportError(msg: string): void {
    this.onError(msg);
  }
}

/**
 * 内置 PDF 查看器：ArkWeb Web 组件 + 随包内置的 pdf.js（rawfile/pdfjs），
 * 不依赖系统 PDF 能力，也不跳出应用。
 * 路由参数：path（沙箱文件路径）、title（资料标题）、fileName（文件名）。
 */
@Entry
@Component
struct PdfViewer {
  @StorageProp('isDark') isDark: boolean = false;
  @State title: string = 'PDF 预览';
  @State fileName: string = '';
  @State filePath: string = '';
  @State pageIndex: number = 0;
  @State pageCount: number = 0;
  @State zoom: number = 1;
  @State loading: boolean = true;
  @State loadingText: string = '正在加载 PDF…';
  @State failed: boolean = false;
  @State errMsg: string = '';
  @State ready: boolean = false;
  @State fileReady: boolean = false;
  private url: string = '';
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: PdfViewerBridge = new PdfViewerBridge();
  private b64: util.Base64Helper = new util.Base64Helper();
  private fd: number = -1;
  private fileSize: number = 0;
  private nextPos: number = 0;

  aboutToAppear(): void {
    try {
      const p = router.getParams() as Record<string, Object>;
      if (p !== undefined && p !== null) {
        const t = p['title'];
        if (typeof t === 'string' && (t as string).trim().length > 0) {
          this.title = (t as string).trim();
        }
        const f = p['fileName'];
        if (typeof f === 'string' && (f as string).length > 0) {
          this.fileName = f as string;
        }
        const path = p['path'];
        if (typeof path === 'string' && (path as string).length > 0) {
          this.filePath = path as string;
        }
        const url = p['url'];
        if (typeof url === 'string' && (url as string).length > 0) {
          this.url = url as string;
        }
      }
    } catch (err) {
      this.filePath = '';
    }
    this.bridge.onSize = (): number => this.fileSize;
    this.bridge.onChunk = (offset: number, length: number): string => this.readChunk(offset, length);
    this.bridge.onTotal = (count: number): void => {
      this.pageCount = count;
    };
    this.bridge.onPage = (index: number): void => {
      this.pageIndex = index;
    };
    this.bridge.onReady = (): void => {
      this.loading = false;
      this.failed = false;
      this.ready = true;
    };
    this.bridge.onError = (msg: string): void => {
      this.loading = false;
      this.ready = false;
      this.failed = true;
      this.errMsg = msg;
    };
    this.prepare();
  }

  private localReady(path: string): boolean {
    if (path.length === 0) {
      return false;
    }
    try {
      return fs.statSync(path).size > 0;
    } catch (err) {
      return false;
    }
  }

  /** 从服务端公开 URL 下载 PDF 到本机沙箱：先写 .part 再改名，避免半截文件被当成已缓存 */
  private async downloadTo(url: string, dest: string): Promise<void> {
    const tmp = dest + '.part';
    try {
      fs.unlinkSync(tmp);
    } catch (err) {
    }
    const req = http.createHttp();
    try {
      const opts: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 15000,
        readTimeout: 300000
      };
      const res = await req.request(url, opts);
      if (res.responseCode < 200 || res.responseCode >= 300) {
        throw new Error('下载失败（HTTP ' + res.responseCode + '）');
      }
      const data = res.result as ArrayBuffer;
      if (data === undefined || data === null || data.byteLength <= 0) {
        throw new Error('下载的文件为空');
      }
      const f = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(f.fd, data);
      } finally {
        fs.closeSync(f);
      }
    } catch (e) {
      try {
        fs.unlinkSync(tmp);
      } catch (err) {
      }
      throw e as Error;
    } finally {
      req.destroy();
    }
    try {
      fs.renameSync(tmp, dest);
    } catch (e) {
      try {
        fs.unlinkSync(tmp);
      } catch (err) {
      }
      throw new Error('无法保存 PDF 文件');
    }
  }

  /** 打开前准备：优先用本地文件；只有 url 时先下载到沙箱，再交给 pdf.js 解析 */
  private async prepare(): Promise<void> {
    this.loading = true;
    this.failed = false;
    this.ready = false;
    this.fileReady = false;
    this.errMsg = '';
    this.loadingText = '正在加载 PDF…';
    try {
      let local = this.filePath;
      if (local.length === 0) {
        const root = AppCtx.filesDir();
        if (root.length === 0) {
          throw new Error('本机存储不可用');
        }
        try {
          fs.mkdirSync(root + '/library', true);
        } catch (err) {
        }
        local = root + '/library/pdf-' + Date.now() + '.pdf';
        this.filePath = local;
      }
      if (!this.localReady(local)) {
        if (this.url.length === 0) {
          throw new Error('文件无法读取');
        }
        this.loadingText = '正在下载 PDF…';
        await this.downloadTo(this.url, local);
      }
      this.openFile();
      if (this.fd < 0 || this.fileSize <= 0) {
        throw new Error('文件无法读取');
      }
      this.fileReady = true;
    } catch (e) {
      const err = e as Error;
      this.failed = true;
      this.loading = false;
      this.fileReady = false;
      this.errMsg = err.message.length > 0 ? err.message : '文件无法读取';
    }
  }

  aboutToDisappear(): void {
    this.closeFile();
  }

  // ------------------------------------------------------------ 文件读取

  private openFile(): void {
    this.closeFile();
    if (this.filePath.length === 0) {
      this.fileSize = 0;
      return;
    }
    try {
      const f = fs.openSync(this.filePath, fs.OpenMode.READ_ONLY);
      this.fd = f.fd;
      this.fileSize = fs.statSync(f.fd).size;
      this.nextPos = 0;
    } catch (err) {
      this.fd = -1;
      this.fileSize = 0;
    }
  }

  private closeFile(): void {
    if (this.fd >= 0) {
      try {
        fs.closeSync(this.fd);
      } catch (err) {
      }
      this.fd = -1;
    }
  }

  /** 重开文件并顺序跳过到指定绝对偏移（处理非顺序读取 / 重试） */
  private seekTo(pos: number): boolean {
    this.closeFile();
    try {
      const f = fs.openSync(this.filePath, fs.OpenMode.READ_ONLY);
      this.fd = f.fd;
      this.nextPos = 0;
    } catch (err) {
      this.fd = -1;
      return false;
    }
    const skipBuf = new ArrayBuffer(64 * 1024);
    while (this.nextPos < pos) {
      const want = Math.min(skipBuf.byteLength, pos - this.nextPos);
      try {
        const n = fs.readSync(this.fd, skipBuf, { length: want });
        if (n <= 0) {
          return false;
        }
        this.nextPos += n;
      } catch (err) {
        return false;
      }
    }
    return this.nextPos === pos;
  }

  /** 从沙箱文件读取一段并返回 base64（空串表示失败） */
  private readChunk(offset: number, length: number): string {
    if (this.fd < 0 || this.fileSize <= 0) {
      return '';
    }
    const want = Math.min(length, this.fileSize - offset);
    if (want <= 0) {
      return '';
    }
    if (offset !== this.nextPos) {
      if (!this.seekTo(offset)) {
        return '';
      }
    }
    try {
      const buf = new ArrayBuffer(want);
      const n = fs.readSync(this.fd, buf, { length: want });
      if (n <= 0) {
        return '';
      }
      this.nextPos += n;
      return this.b64.encodeToStringSync(new Uint8Array(buf, 0, n));
    } catch (err) {
      return '';
    }
  }

  // ------------------------------------------------------------ 控制

  private goPrev(): void {
    if (!this.ready || this.pageIndex <= 1) {
      return;
    }
    const target = this.pageIndex - 1;
    this.controller.runJavaScript('window.__pdfGoTo(' + target + ')').catch(() => {
    });
    this.pageIndex = target;
  }

  private goNext(): void {
    if (!this.ready || this.pageIndex >= this.pageCount) {
      return;
    }
    const target = this.pageIndex + 1;
    this.controller.runJavaScript('window.__pdfGoTo(' + target + ')').catch(() => {
    });
    this.pageIndex = target;
  }

  private zoomBy(delta: number): void {
    if (!this.ready) {
      return;
    }
    let next = Math.round((this.zoom + delta) * 100) / 100;
    if (next < 0.5) {
      next = 0.5;
    }
    if (next > 4) {
      next = 4;
    }
    if (Math.abs(next - this.zoom) < 0.001) {
      return;
    }
    this.zoom = next;
    this.controller.runJavaScript('window.__pdfSetZoom(' + next + ')').catch(() => {
    });
  }

  private retry(): void {
    this.loading = true;
    this.failed = false;
    this.ready = false;
    this.errMsg = '';
    this.pageIndex = 0;
    this.pageCount = 0;
    this.prepare().then(() => {
      if (this.fileReady) {
        try {
          this.controller.refresh();
        } catch (err) {
          toast('刷新失败');
        }
      }
    });
  }

  /** 兜底：用系统其他应用打开 */
  private openExternal(): void {
    if (this.filePath.length === 0) {
      return;
    }
    const ctx = AppCtx.get();
    if (ctx === null) {
      toast('无法打开文件');
      return;
    }
    try {
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri: fileUri.getUriFromPath(this.filePath),
        type: 'application/pdf',
        flags: wantConstant.Flags.FLAG_AUTH_READ_URI_PERMISSION
      };
      ctx.startAbility(want).catch(() => {
        toast('没有找到能打开 PDF 的应用');
      });
    } catch (err) {
      toast('打开失败');
    }
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  @Builder
  toolButton(label: string, enabled: boolean, onTap: () => void) {
    Text(label)
      .fontSize(17)
      .fontColor(enabled ? this.ink() : pal(this.isDark).ink4)
      .textAlign(TextAlign.Center)
      .width(38)
      .height(38)
      .borderRadius(19)
      .border({ width: 1.4, color: enabled ? pal(this.isDark).line : pal(this.isDark).card })
      .onClick(() => {
        if (enabled) {
          onTap();
        }
      })
  }

  @Builder
  failedPanel() {
    Column() {
      Text('打不开这份 PDF')
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.ink())
      Text(this.errMsg.length > 0 ? this.errMsg : '文件无法读取')
        .fontSize(13)
        .fontColor(this.ink3())
        .lineHeight(20)
        .textAlign(TextAlign.Center)
        .margin({ top: 8 })
        .padding({ left: 28, right: 28 })
      Row() {
        Text('重试')
          .fontSize(14)
          .fontColor(this.ink())
          .padding({ left: 20, right: 20, top: 10, bottom: 10 })
          .borderRadius(999)
          .border({ width: 1.4, color: pal(this.isDark).line })
          .margin({ right: 10 })
          .onClick(() => {
            this.retry();
          })
        Text('用其他应用打开')
          .fontSize(14)
          .fontColor(pal(this.isDark).onInk)
          .padding({ left: 20, right: 20, top: 10, bottom: 10 })
          .borderRadius(999)
          .backgroundColor(this.ink())
          .onClick(() => {
            this.openExternal();
          })
      }
      .margin({ top: 20 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  bottomBar() {
    Row() {
      this.toolButton('‹', this.pageIndex > 1, () => {
        this.goPrev();
      })
      Text((this.pageIndex < 1 ? 1 : this.pageIndex) + ' / ' + this.pageCount)
        .fontFamily('monospace')
        .fontSize(13)
        .fontColor(this.ink())
        .margin({ left: 10, right: 10 })
        .constraintSize({ minWidth: 64 })
        .textAlign(TextAlign.Center)
      this.toolButton('›', this.pageIndex < this.pageCount, () => {
        this.goNext();
      })

      Blank()

      this.toolButton('−', this.zoom > 0.5, () => {
        this.zoomBy(-0.25);
      })
      Text(Math.round(this.zoom * 100) + '%')
        .fontFamily('monospace')
        .fontSize(12.5)
        .fontColor(this.ink())
        .textAlign(TextAlign.Center)
        .width(56)
      this.toolButton('+', this.zoom < 4, () => {
        this.zoomBy(0.25);
      })
    }
    .width('100%')
    .height(58)
    .padding({ left: 18, right: 18 })
    .backgroundColor(pal(this.isDark).bg)
    .border({ width: { top: 1 }, color: pal(this.isDark).line })
  }

  build() {
    Column() {
      PageHeader({
        title: this.title,
        subtitle: this.fileName.length > 0 ? this.fileName : '内置 PDF 查看器'
      })

      Stack() {
        if (!this.failed && this.fileReady) {
          Web({ src: VIEWER_URL, controller: this.controller })
            .width('100%')
            .height('100%')
            .javaScriptAccess(true)
            .domStorageAccess(true)
            .fileAccess(true)
            .javaScriptProxy({
              object: this.bridge,
              name: 'uniPdfBridge',
              methodList: ['getSize', 'readChunk', 'reportTotal', 'reportPage', 'reportReady', 'reportError'],
              controller: this.controller
            })
        }

        if (this.loading) {
          Column() {
            LoadingProgress()
              .width(36)
              .height(36)
              .color(this.ink3())
            Text(this.loadingText)
              .fontSize(12.5)
              .fontColor(this.ink3())
              .margin({ top: 10 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor(pal(this.isDark).bg)
        }

        if (this.failed) {
          this.failedPanel()
        }
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor(pal(this.isDark).bg)

      if (this.ready && !this.failed) {
        this.bottomBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
