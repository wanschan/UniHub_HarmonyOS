import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { Config } from '../common/Config';
import { AuthStore } from '../auth/AuthStore';
import { jArr, jObj, jStr } from '../common/JsonUtil';
import { TimetableStore, Upcoming } from './TimetableStore';
import { Homework, HomeworkStore } from './HomeworkStore';

export class AiMessage {
  role: string;
  content: string;

  constructor(role: string, content: string) {
    this.role = role;
    this.content = content;
  }
}

interface ChatReqMessage {
  role: string;
  content: string;
}

interface ChatReqThinking {
  type: string;
}

interface ChatReqBody {
  model: string;
  messages: ChatReqMessage[];
  stream: boolean;
  thinking: ChatReqThinking;
  temperature: number;
  max_tokens: number;
}

function pad2(v: number): string {
  return v < 10 ? '0' + v : '' + v;
}

function weekName(d: Date): string {
  const names: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
  return names[d.getDay()];
}

/** 当前请求句柄：新对话 / 退出页面时 cancel() 断开连接 */
export class AiStreamHandle {
  cancelled: boolean = false;
  req: http.HttpRequest | null = null;

  cancel(): void {
    this.cancelled = true;
    const r = this.req;
    if (r !== null) {
      try {
        r.destroy();
      } catch (err) {
      }
    }
    this.req = null;
  }
}

/**
 * AI 助手：接 DeepSeek 官方 API（流式输出），请求体带本机课表 / 作业 / 时间作上下文。
 * 对应 Android AiAssistant。Key 为空或联网失败时界面层退回 localReply()。
 */
export class AiAssistant {
  private static readonly BASE_URL_DEFAULT: string = 'https://api.deepseek.com';
  private static readonly MAX_HISTORY: number = 16;

  static isConfigured(): boolean {
    return Config.DEEPSEEK_API_KEY.trim().length > 0;
  }

  static modelName(): string {
    const m = Config.DEEPSEEK_MODEL.trim();
    return m.length > 0 ? m : 'deepseek-flash';
  }

  static modelDisplayName(): string {
    const m = AiAssistant.modelName();
    if (m === 'deepseek-flash') {
      return 'DeepSeek-V4.1-Flash';
    }
    if (m === 'deepseek-v4-pro') {
      return 'DeepSeek-V4-Pro';
    }
    return m;
  }

  static availableModels(): string[] {
    return AiAssistant.isConfigured() ? [AiAssistant.modelDisplayName()] : [];
  }

  /**
   * 调 DeepSeek `/chat/completions`（stream=true）。
   * 回调都在网络回调线程里触发，调用方自行切回 UI 线程更新状态。
   */
  static stream(history: AiMessage[], prompt: string, onDelta: (delta: string) => void,
    onDone: (full: string) => void, onError: (msg: string) => void): AiStreamHandle {
    const handle = new AiStreamHandle();
    const base = (Config.DEEPSEEK_BASE_URL.trim().length > 0
      ? Config.DEEPSEEK_BASE_URL.trim() : AiAssistant.BASE_URL_DEFAULT).replace(/\/+$/, '');
    const url = base + '/chat/completions';
    const bodyText = AiAssistant.buildRequestBody(history, prompt);
    const req = http.createHttp();
    handle.req = req;

    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    let buffer = '';
    let full = '';
    let sawContent = false;
    let finished = false;

    const finishError = (msg: string): void => {
      if (finished || handle.cancelled) {
        return;
      }
      finished = true;
      handle.req = null;
      onError(msg);
    };

    const finishDone = (): void => {
      if (finished || handle.cancelled) {
        return;
      }
      finished = true;
      handle.req = null;
      if (!sawContent || full.trim().length === 0) {
        onError('空回复');
      } else {
        onDone(full);
      }
    };

    const consumeLines = (flush: boolean): void => {
      while (true) {
        const nl = buffer.indexOf('\n');
        if (nl < 0) {
          break;
        }
        const line = buffer.substring(0, nl).trim();
        buffer = buffer.substring(nl + 1);
        AiAssistant.handleSseLine(line, (d: string) => {
          if (handle.cancelled) {
            return;
          }
          if (d.length > 0) {
            sawContent = true;
            full += d;
            onDelta(d);
          }
        });
      }
      if (flush && buffer.trim().length > 0) {
        AiAssistant.handleSseLine(buffer.trim(), (d: string) => {
          if (!handle.cancelled && d.length > 0) {
            sawContent = true;
            full += d;
            onDelta(d);
          }
        });
        buffer = '';
      }
    };

    req.on('dataReceive', (data: ArrayBuffer) => {
      if (handle.cancelled) {
        return;
      }
      try {
        buffer += decoder.decodeToString(new Uint8Array(data));
        consumeLines(false);
      } catch (err) {
      }
    });

    req.on('dataEnd', () => {
      if (handle.cancelled) {
        return;
      }
      consumeLines(true);
      finishDone();
    });

    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'text/event-stream',
        'Authorization': 'Bearer ' + Config.DEEPSEEK_API_KEY.trim()
      },
      extraData: bodyText,
      connectTimeout: 15000,
      readTimeout: 60000
    };

    req.requestInStream(url, opts).then((code: number) => {
      if (handle.cancelled) {
        return;
      }
      if (code < 200 || code >= 300) {
        finishError('HTTP ' + code);
      }
    }).catch((e: Error) => {
      finishError('Error: ' + e.message);
    });

    return handle;
  }

  private static handleSseLine(line: string, emit: (delta: string) => void): void {
    if (!line.startsWith('data:')) {
      return;
    }
    const data = line.substring(5).trim();
    if (data === '[DONE]' || data.length === 0) {
      return;
    }
    const root = jObj(JSON.parse(data) as Object);
    if (root === null) {
      return;
    }
    const choices = jArr(root['choices']);
    if (choices === null || choices.length === 0) {
      return;
    }
    const first = jObj(choices[0]);
    if (first === null) {
      return;
    }
    const delta = jObj(first['delta']);
    if (delta === null) {
      return;
    }
    const content = jStr(delta['content']);
    if (content.length > 0) {
      emit(content);
    }
  }

  private static buildRequestBody(history: AiMessage[], prompt: string): string {
    const messages: ChatReqMessage[] = [];
    messages.push({ role: 'system', content: AiAssistant.systemPrompt() });
    const from = history.length > AiAssistant.MAX_HISTORY ? history.length - AiAssistant.MAX_HISTORY : 0;
    for (let i = from; i < history.length; i++) {
      const m = history[i];
      messages.push({ role: m.role, content: m.content });
    }
    messages.push({ role: 'user', content: prompt });
    const body: ChatReqBody = {
      model: AiAssistant.modelName(),
      messages: messages,
      stream: true,
      thinking: { type: 'disabled' },
      temperature: 0.7,
      max_tokens: 1200
    };
    return JSON.stringify(body);
  }

  private static dayText(label: string): string {
    if (label === '今日课程') {
      return '今天';
    }
    if (label === '明日课程') {
      return '明天';
    }
    return label.replace('课程', '');
  }

  private static systemPrompt(): string {
    let sb = '';
    const name = AuthStore.displayName().trim();
    sb += '你是 CJIntelligence，UniHub 校园 App 里的 AI 助手，用户是大学生';
    if (name.length > 0) {
      sb += '（' + name + '）';
    }
    sb += '。回答用简体中文，简洁、友好、口语化。\n';
    sb += '自称 CJIntelligence：被问到名字 / 你是谁时，明确回答你叫 CJIntelligence，不要说自己是别的助手。\n';
    sb += '输出纯文本：不要用 Markdown 的 #、*、**、`、表格等标记；分点用「1. 」「· 」开头。\n';
    const now = new Date();
    sb += '当前时间：' + now.getFullYear() + '-' + pad2(now.getMonth() + 1) + '-' + pad2(now.getDate()) + ' ' +
      pad2(now.getHours()) + ':' + pad2(now.getMinutes()) + ' ' + weekName(now) + '。\n';

    let upcoming: Upcoming[] = [];
    try {
      upcoming = TimetableStore.upcoming(6);
    } catch (err) {
      upcoming = [];
    }
    if (upcoming.length > 0) {
      sb += '【本机课表·接下来要上的课】\n';
      for (let i = 0; i < upcoming.length; i++) {
        const up = upcoming[i];
        const day = AiAssistant.dayText(up.dayLabel);
        const time = TimetableStore.formatHhmm(up.startMin);
        const place = up.course.place.trim().length > 0 ? '（' + up.course.place + '）' : '';
        sb += '- ' + day + ' ' + time + ' ' + up.course.name + place + '\n';
      }
    } else {
      sb += '【本机课表】暂无数据。\n';
    }

    const homework = HomeworkStore.load();
    if (homework.length > 0) {
      const nowMs = Date.now();
      const pending: Homework[] = [];
      const overdue: Homework[] = [];
      for (let i = 0; i < homework.length; i++) {
        const h = homework[i];
        if (!h.isDone() && (h.dueAt === 0 || h.dueAt >= nowMs)) {
          pending.push(h);
        } else if (!h.isDone() && h.dueAt > 0 && h.dueAt < nowMs) {
          overdue.push(h);
        }
      }
      pending.sort((a: Homework, b: Homework) => {
        const av = a.dueAt === 0 ? Number.MAX_SAFE_INTEGER : a.dueAt;
        const bv = b.dueAt === 0 ? Number.MAX_SAFE_INTEGER : b.dueAt;
        return av - bv;
      });
      overdue.sort((a: Homework, b: Homework) => b.dueAt - a.dueAt);
      sb += '【本机作业】未交 ' + (pending.length + overdue.length) + ' 条，共 ' + homework.length + ' 条：\n';
      for (let i = 0; i < pending.length && i < 6; i++) {
        const h = pending[i];
        const due = h.dueAt > 0
          ? HomeworkStore.dueText(h.dueAt) + '（' + HomeworkStore.countdownText(h.dueAt, nowMs) + '）'
          : '无截止时间';
        sb += '- ' + h.displayName() + ' — ' + due + '\n';
      }
      for (let i = 0; i < overdue.length && i < 4; i++) {
        const h = overdue[i];
        sb += '- ' + h.displayName() + ' — 已截止（' + HomeworkStore.dueText(h.dueAt) + '）\n';
      }
    } else {
      sb += '【本机作业】暂无数据。\n';
    }

    sb += '涉及课表 / 作业 / 时间时以上面数据为准；没问到就不必主动罗列数据。';
    return sb;
  }

  // ------------------------------------------------------------ 本地兜底（无 Key / 断网）

  private static has(q: string, words: string[]): boolean {
    const low = q.toLowerCase();
    for (let i = 0; i < words.length; i++) {
      if (low.indexOf(words[i].toLowerCase()) >= 0) {
        return true;
      }
    }
    return false;
  }

  /** 本机规则回复：不联网，按关键词读课表 / 作业 / 时间 */
  static localReply(prompt: string): string {
    const q = prompt.trim();
    if (q.length === 0) {
      return '想聊点什么？';
    }
    if (AiAssistant.has(q, ['你好', '在吗', '嗨', 'hello', 'hi', '早上好', '中午好', '晚上好', '早安'])) {
      return AiAssistant.greeting();
    }
    if (AiAssistant.has(q, ['几点', '时间', '日期', '几号', '星期', '周几', 'today'])) {
      return AiAssistant.nowText();
    }
    if (AiAssistant.has(q, ['作业', '截止', '待交', '没交', '要交', 'ddl', '任务'])) {
      return AiAssistant.localHomework();
    }
    if (AiAssistant.has(q, ['课', '上课', '早八', '课表', '下一节', '明天', '今天', '下午', '上午', '晚上'])) {
      return AiAssistant.localTimetable();
    }
    if (AiAssistant.has(q, ['你是谁', '介绍', '能做什么', '功能', '帮助', '怎么用'])) {
      return AiAssistant.about();
    }
    return '这个问题我暂时答不了——现在只接了本机的课表、作业和时间三块数据。\n' +
      '换个问法试试，比如「今天有什么课」或「最近要交什么作业」。';
  }

  private static greeting(): string {
    const name = AuthStore.displayName().trim();
    const who = name.length > 0 ? '，' + name : '';
    return '在的' + who + '。\n想先看今天的课，还是最近要交的作业？';
  }

  private static nowText(): string {
    const now = new Date();
    const hm = pad2(now.getHours()) + ':' + pad2(now.getMinutes());
    const date = (now.getMonth() + 1) + '月' + now.getDate() + '日 ' + weekName(now);
    const hour = now.getHours();
    let hint = '';
    if (hour < 6) {
      hint = '已经很晚了，早点休息。';
    } else if (hour < 9) {
      hint = '新的一天，先看下今天有没有早八。';
    } else if (hour < 12) {
      hint = '上午好。';
    } else if (hour < 14) {
      hint = '中午了，记得吃饭。';
    } else if (hour < 18) {
      hint = '下午好。';
    } else if (hour < 23) {
      hint = '晚上好。';
    } else {
      hint = '夜深了，别熬太晚。';
    }
    return '现在是 ' + date + ' ' + hm + '。\n' + hint;
  }

  private static localHomework(): string {
    const all = HomeworkStore.load();
    if (all.length === 0) {
      return '还没有导入作业。\n去首页「工具启动」里打开作业导入，我就能帮你盯截止时间了。';
    }
    const now = Date.now();
    const pending: Homework[] = [];
    const overdue: Homework[] = [];
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (!h.isDone() && (h.dueAt === 0 || h.dueAt >= now)) {
        pending.push(h);
      } else if (!h.isDone() && h.dueAt > 0 && h.dueAt < now) {
        overdue.push(h);
      }
    }
    pending.sort((a: Homework, b: Homework) => {
      const av = a.dueAt === 0 ? Number.MAX_SAFE_INTEGER : a.dueAt;
      const bv = b.dueAt === 0 ? Number.MAX_SAFE_INTEGER : b.dueAt;
      return av - bv;
    });
    overdue.sort((a: Homework, b: Homework) => b.dueAt - a.dueAt);

    if (pending.length === 0 && overdue.length === 0) {
      return '作业都交完了，共 ' + all.length + ' 条。\n可以安心做自己的事。';
    }

    let sb = '还有 ' + (pending.length + overdue.length) + ' 条作业没交：\n';
    for (let i = 0; i < pending.length && i < 4; i++) {
      const h = pending[i];
      const due = h.dueAt > 0
        ? HomeworkStore.dueText(h.dueAt) + '（' + HomeworkStore.countdownText(h.dueAt, now) + '）'
        : '无截止时间';
      sb += '· ' + h.displayName() + ' — ' + due + '\n';
    }
    if (pending.length > 4) {
      sb += '· …还有 ' + (pending.length - 4) + ' 条\n';
    }
    for (let i = 0; i < overdue.length && i < 2; i++) {
      const h = overdue[i];
      sb += '· ' + h.displayName() + ' — 已截止（' + HomeworkStore.dueText(h.dueAt) + '）\n';
    }
    if (overdue.length > 2) {
      sb += '· …还有 ' + (overdue.length - 2) + ' 条已截止\n';
    }
    sb += '\n完整清单在首页的作业入口里。';
    return sb.trim();
  }

  private static localTimetable(): string {
    if (TimetableStore.isEmpty()) {
      return '课表还是空的。\n先在首页导入课表，我就能提醒你下一节上什么了。';
    }
    const list = TimetableStore.upcoming(4);
    if (list.length === 0) {
      return '接下来 7 天没有课了。\n这段时间正好处理作业。';
    }
    let sb = '接下来要上的课：\n';
    for (let i = 0; i < list.length; i++) {
      const up = list[i];
      const c = up.course;
      const day = AiAssistant.dayText(up.dayLabel);
      const time = TimetableStore.formatHhmm(up.startMin);
      const place = c.place.trim().length > 0 ? '（' + c.place + '）' : '';
      sb += '· ' + day + ' ' + time + ' ' + c.name + place + '\n';
    }
    sb += '\n完整课表在底部「课表」里。';
    return sb.trim();
  }

  private static about(): string {
    return '我是 CJIntelligence，UniHub 里的 AI 助手，能读本机的课表、作业和时间。\n' +
      '可以问我：\n' +
      '· 今天有什么课\n' +
      '· 最近要交哪些作业\n' +
      '· 现在几点';
  }
}
