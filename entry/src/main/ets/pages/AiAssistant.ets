import { AiAssistant, AiMessage, AiStreamHandle } from '../data/AiAssistant';
import { pal } from '../common/Theme';
import { back } from '../common/Ui';

const SUGGESTIONS: string[] = ['今天有什么课', '最近要交哪些作业', '现在几点'];

/** AI 助手（对应 Android AiAssistantActivity）：DeepSeek 流式对话，无 Key / 断网退回本机规则 */
@Entry
@Component
struct AiAssistantPage {
  @StorageProp('isDark') isDark: boolean = false;
  @State messages: AiMessage[] = [];
  @State draftText: string = '';
  @State thinking: boolean = false;
  @State input: string = '';
  @State modelLabel: string = '';
  private handle: AiStreamHandle | null = null;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.modelLabel = AiAssistant.isConfigured()
      ? AiAssistant.modelDisplayName() : '本地模式';
  }

  aboutToDisappear(): void {
    if (this.handle !== null) {
      this.handle.cancel();
      this.handle = null;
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

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private scrollBottom(): void {
    setTimeout(() => {
      try {
        this.scroller.scrollEdge(Edge.Bottom);
      } catch (err) {
      }
    }, 60);
  }

  private push(role: string, content: string): void {
    const next: AiMessage[] = [];
    for (let i = 0; i < this.messages.length; i++) {
      next.push(this.messages[i]);
    }
    next.push(new AiMessage(role, content));
    this.messages = next;
    this.scrollBottom();
  }

  private clearChat(): void {
    if (this.handle !== null) {
      this.handle.cancel();
      this.handle = null;
    }
    this.messages = [];
    this.draftText = '';
    this.thinking = false;
    this.busyReset();
  }

  private busyReset(): void {
    this.thinking = false;
  }

  private send(text: string): void {
    const prompt = text.trim();
    if (prompt.length === 0 || this.thinking) {
      return;
    }
    const history: AiMessage[] = [];
    for (let i = 0; i < this.messages.length; i++) {
      history.push(this.messages[i]);
    }
    this.push('user', prompt);
    this.input = '';

    if (!AiAssistant.isConfigured()) {
      this.push('assistant', AiAssistant.localReply(prompt));
      return;
    }

    this.thinking = true;
    this.draftText = '';
    this.scrollBottom();
    this.handle = AiAssistant.stream(history, prompt, (delta: string) => {
      this.draftText = this.draftText + delta;
      this.scrollBottom();
    }, (full: string) => {
      this.messages = this.messagesAppend(this.messages, new AiMessage('assistant', full));
      this.draftText = '';
      this.thinking = false;
      this.handle = null;
      this.scrollBottom();
    }, (errMsg: string) => {
      const fallback = AiAssistant.localReply(prompt);
      this.messages = this.messagesAppend(this.messages,
        new AiMessage('assistant', fallback + '\n\n（联网失败：' + errMsg + '）'));
      this.draftText = '';
      this.thinking = false;
      this.handle = null;
      this.scrollBottom();
    });
  }

  private messagesAppend(list: AiMessage[], item: AiMessage): AiMessage[] {
    const next: AiMessage[] = [];
    for (let i = 0; i < list.length; i++) {
      next.push(list[i]);
    }
    next.push(item);
    return next;
  }

  @Builder
  bubble(msg: AiMessage) {
    Row() {
      if (msg.role === 'user') {
        Blank()
      }
      Text(msg.content)
        .fontSize(14)
        .lineHeight(21)
        .fontColor(msg.role === 'user' ? pal(this.isDark).onInk : this.ink())
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(msg.role === 'user' ? this.ink() : pal(this.isDark).card)
        .borderRadius(16)
        .constraintSize({ maxWidth: '82%' })
        .copyOption(CopyOptions.LocalDevice)
      if (msg.role !== 'user') {
        Blank()
      }
    }
    .width('100%')
    .margin({ top: 10 })
  }

  build() {
    Column() {
      // 顶部（对应 Android AiAssistantActivity.buildHeader）：收起圆钮 + 星芒 AI 助手 + 新对话
      Stack() {
        Row() {
          Text('×')
            .fontSize(20)
            .fontColor(this.ink())
            .textAlign(TextAlign.Center)
            .width(38)
            .height(38)
            .borderRadius(19)
            .border({ width: 1.3, color: pal(this.isDark).line })
            .onClick(() => {
              back();
            })
          Blank()
          Text('新对话')
            .fontSize(13)
            .fontColor(pal(this.isDark).ink2)
            .padding({ left: 8, right: 4, top: 8, bottom: 8 })
            .onClick(() => {
              this.clearChat();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Row() {
          Image($r('app.media.ic_ai_sparkle'))
            .width(17)
            .height(17)
          Text('AI 助手')
            .fontSize(15.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink())
            .margin({ left: 7 })
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 6, bottom: 10 })

      Scroll(this.scroller) {
        Column() {
          if (this.messages.length === 0 && this.draftText.length === 0) {
            Column() {
              Stack() {
                Text('AI')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(pal(this.isDark).onInk)
              }
              .width(56)
              .height(56)
              .borderRadius(28)
              .backgroundColor(this.ink())

              Text('你好，我是 CJIntelligence')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.ink())
                .margin({ top: 14 })
              Text('可以问我今天的课、最近的作业，或者现在几点。')
                .fontSize(12.5)
                .fontColor(this.ink3())
                .textAlign(TextAlign.Center)
                .margin({ top: 8 })

              Row() {
                ForEach(SUGGESTIONS, (s: string) => {
                  Text(s)
                    .fontSize(12)
                    .fontColor(this.ink2())
                    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                    .backgroundColor(pal(this.isDark).card)
                    .borderRadius(12)
                    .margin({ left: 4, right: 4 })
                    .onClick(() => {
                      this.send(s);
                    })
                }, (s: string) => s)
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .margin({ top: 18 })
            }
            .width('100%')
            .padding({ top: 60 })
          }

          ForEach(this.messages, (msg: AiMessage, idx: number) => {
            this.bubble(msg)
          }, (msg: AiMessage, idx: number) => idx + '-' + msg.role + '-' + msg.content.length)

          if (this.draftText.length > 0) {
            this.bubble(new AiMessage('assistant', this.draftText))
          } else if (this.thinking) {
            Row() {
              Text('正在思考…')
                .fontSize(13)
                .fontColor(this.ink3())
                .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                .backgroundColor(pal(this.isDark).card)
                .borderRadius(16)
              Blank()
            }
            .width('100%')
            .margin({ top: 10 })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 16 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      // 输入条
      Row() {
        TextInput({ text: this.input, placeholder: '问问课表、作业或时间…' })
          .height(44)
          .fontSize(14)
          .fontColor(this.ink())
          .placeholderColor(pal(this.isDark).ink4)
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(14)
          .padding({ left: 14, right: 14 })
          .layoutWeight(1)
          .onChange((v: string) => {
            this.input = v;
          })
          .onSubmit(() => {
            this.send(this.input);
          })
        Text('发送')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(pal(this.isDark).onInk)
          .textAlign(TextAlign.Center)
          .height(44)
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.thinking ? this.ink3() : this.ink())
          .borderRadius(14)
          .margin({ left: 8 })
          .onClick(() => {
            this.send(this.input);
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 12 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}
