import { TINT_BG, TINT_FG } from '../common/Theme';

/** 与 Android AvatarView 相同的配色顺序：蓝 / 玫瑰 / 陶 / 沙 / 紫 / 鼠尾草 */
const PALETTE: number[] = [0, 5, 3, 2, 1, 4];

function avatarIdx(ownerId: string): number {
  let h = 0;
  for (let i = 0; i < ownerId.length; i++) {
    h = (h * 31 + ownerId.charCodeAt(i)) % 1000003;
  }
  h = h < 0 ? -h : h;
  return PALETTE[h % PALETTE.length];
}

/** 圆形头像：有自定义头像就显示网络图，没有就退回「首字 + 稳定配色」占位 */
@Component
export struct AvatarView {
  @Prop ownerId: string = '';
  @Prop name: string = '';
  @Prop @Watch('onUrlChange') url: string = '';
  @Prop avatarSize: number = 34;
  @Prop textSize: number = 13;
  @State failed: boolean = false;

  onUrlChange(): void {
    this.failed = false;
  }

  private letter(): string {
    const s = this.name.trim();
    if (s.length === 0) {
      return '?';
    }
    return s.substring(0, 1).toUpperCase();
  }

  private tint(): number {
    return avatarIdx(this.ownerId);
  }

  build() {
    Stack() {
      if (this.url.length > 0 && !this.failed) {
        Image(this.url)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .borderRadius(this.avatarSize / 2)
          .onError(() => {
            this.failed = true;
          })
      } else {
        Text(this.letter())
          .fontSize(this.textSize)
          .fontWeight(FontWeight.Bold)
          .fontColor(TINT_FG[this.tint()])
          .textAlign(TextAlign.Center)
      }
    }
    .width(this.avatarSize)
    .height(this.avatarSize)
    .borderRadius(this.avatarSize / 2)
    .backgroundColor(TINT_BG[this.tint()])
    .clip(true)
  }
}
