import { pal } from '../common/Theme';
import { back } from '../common/Ui';

/**
 * 二级页头部（对应 Android BasePageActivity.buildHeader，compact 对应取件码/地图页自有顶栏）：
 * 返回圆钮 + 大标题 + 副标题。
 */
@Component
export struct PageHeader {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop compact: boolean = false;
  @Prop actionText: string = '';
  onAction: () => void = () => {};

  build() {
    Row() {
      Text('←')
        .fontSize(17)
        .fontColor(pal(this.isDark).ink)
        .textAlign(TextAlign.Center)
        .width(38)
        .height(38)
        .borderRadius(19)
        .border({ width: 1.5, color: pal(this.isDark).line })
        .onClick(() => {
          back();
        })
      Column() {
        Text(this.title)
          .fontSize(this.compact ? 19 : 21)
          .fontWeight(FontWeight.Medium)
          .fontColor(pal(this.isDark).ink)
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(this.compact ? 11 : 11.5)
            .fontColor(pal(this.isDark).ink3)
            .margin({ top: 4 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 12 })
      .layoutWeight(1)
      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontSize(13)
          .fontColor(pal(this.isDark).ink2)
          .padding({ left: 8, right: 4, top: 8, bottom: 8 })
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({
      left: this.compact ? 16 : 18,
      right: this.compact ? 16 : 18,
      top: 8,
      bottom: 10
    })
  }
}
