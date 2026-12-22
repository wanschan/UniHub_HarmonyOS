import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { pal } from '../common/Theme';
import { back, toast } from '../common/Ui';
import { AuthStore } from '../auth/AuthStore';
import { CirclesApi } from '../data/CirclesApi';
import { LibraryItem, LibraryStore } from '../data/LibraryStore';
import { PlaceStore } from '../data/PlaceStore';

const CIRCLES: string[] = ['学习互助', '二手书市', '美食探店', '电竞开黑'];
const STUDY_CIRCLE: string = '学习互助';
const FOOD_CIRCLE: string = '美食探店';

function readImageBase64(uri: string): string {
  const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
  try {
    const stat = fileIo.statSync(file.fd);
    if (stat.size <= 0) {
      throw new Error('图片为空');
    }
    const buf = new ArrayBuffer(stat.size);
    const n = fileIo.readSync(file.fd, buf);
    const bytes = new Uint8Array(buf).slice(0, n);
    const helper = new util.Base64Helper();
    return helper.encodeToStringSync(bytes);
  } finally {
    fileIo.closeSync(file);
  }
}

function mimeOf(uri: string): string {
  const lower = uri.toLowerCase();
  if (lower.indexOf('.png') >= 0) {
    return 'image/png';
  }
  if (lower.indexOf('.webp') >= 0) {
    return 'image/webp';
  }
  if (lower.indexOf('.gif') >= 0) {
    return 'image/gif';
  }
  return 'image/jpeg';
}

/** 发布动态页（对应 Android ComposePostActivity） */
@Entry
@Component
struct ComposePost {
  @StorageProp('isDark') isDark: boolean = false;
  @State chosen: string = CIRCLES[0];
  @State content: string = '';
  @State uris: string[] = [];
  @State submitting: boolean = false;
  /** 地点（仅美食探店圈子显示；空串表示不挂） */
  @State place: string = '';
  @State placePickOpen: boolean = false;
  @State placeInput: string = '';
  /** 关联的资料库资料（仅学习互助圈子显示；空串表示不挂） */
  @State linkId: string = '';
  @State linkTitle: string = '';
  @State pickOpen: boolean = false;
  @State libItems: LibraryItem[] = [];

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private card(): string {
    return pal(this.isDark).card;
  }

  private async pickImages(): Promise<void> {
    const remain = 9 - this.uris.length;
    if (remain <= 0) {
      toast('最多 9 张');
      return;
    }
    try {
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = remain;
      const picker = new photoAccessHelper.PhotoViewPicker();
      const result = await picker.select(opts);
      const picked = result.photoUris;
      if (picked.length === 0) {
        return;
      }
      const next = this.uris.slice();
      for (let i = 0; i < picked.length && next.length < 9; i++) {
        next.push(picked[i]);
      }
      this.uris = next;
    } catch (e) {
      const err = e as Error;
      toast('选图失败：' + err.message);
    }
  }

  private removeImage(idx: number): void {
    const next = this.uris.slice();
    next.splice(idx, 1);
    this.uris = next;
  }

  private openPicker(): void {
    this.libItems = LibraryStore.list();
    this.pickOpen = true;
  }

  private chooseLib(it: LibraryItem): void {
    this.linkId = it.id;
    this.linkTitle = it.title;
    this.pickOpen = false;
  }

  private clearLink(): void {
    this.linkId = '';
    this.linkTitle = '';
  }

  /** 切换圈子：地点只在「美食探店」可选，关联资料只在「学习互助」可选，切走时清掉避免脏数据 */
  private selectCircle(c: string): void {
    this.chosen = c;
    if (c !== FOOD_CIRCLE && this.place.length > 0) {
      this.place = '';
    }
    if (c !== STUDY_CIRCLE && this.linkId.length > 0) {
      this.linkId = '';
      this.linkTitle = '';
    }
  }

  private openPlacePicker(): void {
    this.placeInput = this.place;
    this.placePickOpen = true;
  }

  private confirmPlace(): void {
    this.place = this.placeInput.replace(new RegExp('[\\r\\n]+', 'g'), ' ').trim();
    this.placePickOpen = false;
  }

  private clearPlace(): void {
    this.place = '';
  }

  private async submit(): Promise<void> {
    if (this.submitting) {
      return;
    }
    const text = this.content.trim();
    if (text.length === 0) {
      toast('写点什么再发布');
      return;
    }
    if (!AuthStore.isLoggedIn()) {
      toast('请先登录');
      return;
    }
    this.submitting = true;
    try {
      const urls: string[] = [];
      for (let i = 0; i < this.uris.length; i++) {
        const uri = this.uris[i];
        const base64 = readImageBase64(uri);
        const url = await CirclesApi.uploadImage(base64, mimeOf(uri), 'pic');
        urls.push(url);
      }
      const email = AuthStore.email();
      const ownerId = email.length > 0 ? email : 'anonymous';
      let name = AuthStore.displayName();
      if (name.length === 0) {
        const at = email.indexOf('@');
        name = at > 0 ? email.substring(0, at) : email;
      }
      // 正文 → 地点标记 → 资料标记（PlaceStore 负责把地点插到资料标记之前）
      const withLink = LibraryStore.attachLink(text, this.linkId, this.linkTitle);
      const finalContent = this.chosen === FOOD_CIRCLE ? PlaceStore.attachPlace(withLink, this.place) : withLink;
      await CirclesApi.publish(this.chosen, finalContent, name, ownerId, urls);
      toast('已发布到「' + this.chosen + '」');
      back();
    } catch (e) {
      const err = e as Error;
      toast('发布失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
    this.submitting = false;
  }

  build() {
    Stack() {
    Column() {
      // 顶部
      Row() {
        Text('✕')
          .fontSize(16)
          .fontColor(this.ink())
          .textAlign(TextAlign.Center)
          .width(38)
          .height(38)
          .borderRadius(999)
          .border({ width: 1.5, color: pal(this.isDark).line })
          .onClick(() => {
            back();
          })
        Text('发布动态')
          .fontSize(19)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .margin({ left: 14 })
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 18, right: 18, top: 10, bottom: 10 })

      Scroll() {
        Column() {
          Text('选择圈子')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ bottom: 9 })

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(CIRCLES, (c: string) => {
              Text(c)
                .fontSize(12.5)
                .fontColor(this.chosen === c ? pal(this.isDark).onInk : this.ink2())
                .padding({ left: 13, right: 13, top: 7, bottom: 7 })
                .backgroundColor(this.chosen === c ? this.ink() : pal(this.isDark).segTrack)
                .borderRadius(999)
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.selectCircle(c);
                })
            }, (c: string) => c)
          }
          .width('100%')

          Text('正文')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 14, bottom: 9 })

          TextArea({ text: this.content, placeholder: '分享你在校园里的新鲜事…' })
            .fontSize(15)
            .fontColor(this.ink())
            .placeholderColor(this.ink3())
            .backgroundColor(pal(this.isDark).segTrack)
            .borderRadius(14)
            .height(150)
            .width('100%')
            .padding(14)
            .onChange((v: string) => {
              this.content = v;
            })

          // 地点（选填）：仅「美食探店」圈子显示，仿话题标签
          if (this.chosen === FOOD_CIRCLE) {
            Text('地点（选填）')
              .fontSize(10.5)
              .letterSpacing(1)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ top: 22, bottom: 9 })

            if (this.place.length > 0) {
              Row() {
                Row() {
                  Image($r('app.media.ic_tool_map'))
                    .width(13)
                    .height(13)
                  Text(this.place)
                    .fontFamily('monospace')
                    .fontSize(11.5)
                    .fontColor('#7A3823')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .margin({ left: 5 })
                }
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .backgroundColor('#FBE2DA')
                .borderRadius(999)
                .layoutWeight(1)

                Text('更换')
                  .fontSize(12)
                  .fontColor(this.ink2())
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.openPlacePicker();
                  })
                Text('清除')
                  .fontSize(12)
                  .fontColor(this.ink2())
                  .padding({ left: 8, right: 4, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.clearPlace();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .padding(12)
              .backgroundColor(pal(this.isDark).segTrack)
              .borderRadius(12)
            } else {
              Row() {
                Text('标个地点，让大家知道你去哪吃')
                  .fontSize(12)
                  .fontColor(this.ink3())
                  .layoutWeight(1)
                Text('添加地点')
                  .fontSize(13)
                  .fontColor(this.ink())
                  .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                  .borderRadius(999)
                  .border({ width: 1.4, color: this.ink() })
                  .margin({ left: 10 })
                  .onClick(() => {
                    this.openPlacePicker();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .padding(12)
              .backgroundColor(pal(this.isDark).segTrack)
              .borderRadius(12)
            }
          }

          // 关联资料（选填）：仅「学习互助」圈子显示，从资料库挑一份挂在动态上
          if (this.chosen === STUDY_CIRCLE) {
            Text('关联资料（选填）')
              .fontSize(10.5)
              .letterSpacing(1)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ top: 22, bottom: 9 })

            if (this.linkId.length > 0) {
              Row() {
                Text('资料')
                  .fontSize(10)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(pal(this.isDark).onInk)
                  .textAlign(TextAlign.Center)
                  .width(38)
                  .height(38)
                  .borderRadius(10)
                  .backgroundColor(this.ink())

                Column() {
                  Text('《' + this.linkTitle + '》')
                    .fontSize(14)
                    .fontColor(this.ink())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text('发布后点这条动态里的资料卡片，可直接跳去资料库查看')
                    .fontSize(10.5)
                    .fontColor(this.ink3())
                    .margin({ top: 3 })
                    .width('100%')
                }
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 10 })
                .layoutWeight(1)

                Text('更换')
                  .fontSize(12)
                  .fontColor(this.ink2())
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.openPicker();
                  })
                Text('清除')
                  .fontSize(12)
                  .fontColor(this.ink2())
                  .padding({ left: 8, right: 4, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.clearLink();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .padding(12)
              .backgroundColor(pal(this.isDark).segTrack)
              .borderRadius(12)
            } else {
              Row() {
                Text('可从资料库挑一份资料挂在这条动态上')
                  .fontSize(12)
                  .fontColor(this.ink3())
                  .layoutWeight(1)
                Text('选资料')
                  .fontSize(13)
                  .fontColor(this.ink())
                  .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                  .borderRadius(999)
                  .border({ width: 1.4, color: this.ink() })
                  .margin({ left: 10 })
                  .onClick(() => {
                    this.openPicker();
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .padding(12)
              .backgroundColor(pal(this.isDark).segTrack)
              .borderRadius(12)
            }
          }

          Text('图片（最多 9 张）')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 22, bottom: 9 })

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.uris, (uri: string, idx: number) => {
              Stack({ alignContent: Alignment.TopEnd }) {
                Image(uri)
                  .width(100)
                  .height(100)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(12)
                  .backgroundColor(pal(this.isDark).segTrack)
                Text('✕')
                  .fontSize(11)
                  .fontColor('#FFFFFF')
                  .textAlign(TextAlign.Center)
                  .width(22)
                  .height(22)
                  .borderRadius(11)
                  .backgroundColor('#A0000000')
                  .margin({ top: 4, right: 4 })
                  .onClick(() => {
                    this.removeImage(idx);
                  })
              }
              .width(100)
              .height(100)
              .margin({ right: 8, bottom: 8 })
            }, (uri: string, idx: number) => idx + '-' + uri)

            if (this.uris.length < 9) {
              Stack() {
                Text('＋')
                  .fontSize(28)
                  .fontColor(this.ink3())
              }
              .width(100)
              .height(100)
              .borderRadius(12)
              .backgroundColor(pal(this.isDark).segTrack)
              .margin({ right: 8, bottom: 8 })
              .onClick(() => {
                this.pickImages();
              })
            }
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 8, bottom: 16 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      // 底部发布栏
      Row() {
        Text(this.submitting ? '发布中…' : '发布')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(pal(this.isDark).onInk)
          .textAlign(TextAlign.Center)
          .height(46)
          .width('100%')
          .backgroundColor(this.submitting ? pal(this.isDark).ink3 : this.ink())
          .borderRadius(999)
          .onClick(() => {
            if (!this.submitting) {
              this.submit();
            }
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10, bottom: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)

      // 从资料库选资料弹层
      if (this.pickOpen) {
        Column() {
          Column() {
            Row() {
              Text('从资料库选资料')
                .fontSize(17)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.ink())
                .layoutWeight(1)
              Text('关闭')
                .fontSize(13)
                .fontColor(this.ink2())
                .padding({ left: 10, right: 4, top: 6, bottom: 6 })
                .onClick(() => {
                  this.pickOpen = false;
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Text('选中后，发布动态会附上这份资料的入口，读者点击卡片即可查看资料详情')
              .fontSize(12)
              .fontColor(this.ink3())
              .lineHeight(19)
              .width('100%')
              .margin({ top: 6, bottom: 8 })

            Scroll() {
              Column() {
                ForEach(this.libItems, (it: LibraryItem) => {
                  Row() {
                    Text(LibraryStore.extOf(it.fileName))
                      .fontSize(10)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.ink())
                      .textAlign(TextAlign.Center)
                      .width(36)
                      .height(36)
                      .borderRadius(10)
                      .backgroundColor(pal(this.isDark).segTrack)

                    Column() {
                      Text(it.title)
                        .fontSize(14)
                        .fontColor(this.ink())
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                      Text(it.category + ' · ' + it.uploader + (it.sample ? ' · 示例' : ''))
                        .fontSize(10.5)
                        .fontColor(this.ink3())
                        .margin({ top: 3 })
                        .width('100%')
                    }
                    .alignItems(HorizontalAlign.Start)
                    .margin({ left: 10 })
                    .layoutWeight(1)

                    if (this.linkId === it.id) {
                      Text('已选')
                        .fontSize(11)
                        .fontColor(pal(this.isDark).onInk)
                        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                        .borderRadius(999)
                        .backgroundColor(this.ink())
                    }
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                  .padding({ top: 10, bottom: 10 })
                  .onClick(() => {
                    this.chooseLib(it);
                  })
                }, (it: LibraryItem) => 'compose-pick-' + it.id)
              }
              .width('100%')
            }
            .width('100%')
            .constraintSize({ maxHeight: 520 })
            .scrollBar(BarState.Off)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 16, bottom: 24 })
          .backgroundColor(pal(this.isDark).bg)
          .borderRadius({ topLeft: 24, topRight: 24 })
          .onClick(() => {
          })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .backgroundColor('#66000000')
        .onClick(() => {
          this.pickOpen = false;
        })
      }

      // 添加地点弹层（仅美食探店）
      if (this.placePickOpen) {
        Column() {
          Column() {
            Text('添加地点')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.ink())
              .width('100%')

            TextInput({ text: this.placeInput, placeholder: '输入店名 / 地点，如「一食堂」' })
              .width('100%')
              .height(44)
              .fontSize(15)
              .fontColor(this.ink())
              .placeholderColor(this.ink3())
              .backgroundColor(pal(this.isDark).segTrack)
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .maxLength(30)
              .margin({ top: 14 })
              .onChange((v: string) => {
                this.placeInput = v;
              })

            Text('常用地点')
              .fontFamily('monospace')
              .fontSize(10.5)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ top: 16, bottom: 8 })

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(PlaceStore.SUGGESTIONS, (sug: string) => {
                Text(sug)
                  .fontSize(12)
                  .fontColor(this.ink2())
                  .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                  .backgroundColor(pal(this.isDark).segTrack)
                  .borderRadius(999)
                  .margin({ right: 6, bottom: 6 })
                  .onClick(() => {
                    this.placeInput = sug;
                  })
              }, (sug: string) => 'sug-' + sug)
            }
            .width('100%')

            Text('确定')
              .fontSize(14.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(pal(this.isDark).onInk)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 13, bottom: 13 })
              .backgroundColor(this.ink())
              .borderRadius(999)
              .margin({ top: 20 })
              .onClick(() => {
                this.confirmPlace();
              })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 16, bottom: 24 })
          .backgroundColor(pal(this.isDark).bg)
          .borderRadius({ topLeft: 24, topRight: 24 })
          .onClick(() => {
          })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .backgroundColor('#66000000')
        .onClick(() => {
          this.placePickOpen = false;
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
