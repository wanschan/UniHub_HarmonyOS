import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';

export interface HttpResp {
  code: number;
  body: string;
}

/** 普通 HTTP 请求，返回状态码 + 文本正文 */
export async function httpText(url: string, method: http.RequestMethod, headers: Record<string, string>,
  body: string | undefined = undefined, readTimeout: number = 20000): Promise<HttpResp> {
  const req = http.createHttp();
  try {
    const opts: http.HttpRequestOptions = {
      method: method,
      header: headers,
      extraData: body,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 12000,
      readTimeout: readTimeout
    };
    const res = await req.request(url, opts);
    let text = '';
    if (typeof res.result === 'string') {
      text = res.result;
    } else {
      text = JSON.stringify(res.result);
    }
    const out: HttpResp = { code: res.responseCode, body: text };
    return out;
  } finally {
    req.destroy();
  }
}

/**
 * 流式 POST（SSE）：每收到一块就回调一次解码后的文本，结束时 resolve 状态码。
 */
export function httpStreamPost(url: string, headers: Record<string, string>, body: string,
  onChunk: (text: string) => void): Promise<number> {
  return new Promise<number>((resolve: (code: number) => void, reject: (err: Error) => void) => {
    const req = http.createHttp();
    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    let status = 0;
    let finished = false;
    req.on('dataReceive', (data: ArrayBuffer) => {
      try {
        const text = decoder.decodeToString(new Uint8Array(data));
        onChunk(text);
      } catch (err) {
      }
    });
    req.on('dataEnd', () => {
      if (!finished) {
        finished = true;
        req.destroy();
        resolve(status);
      }
    });
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: headers,
      extraData: body,
      connectTimeout: 15000,
      readTimeout: 60000
    };
    req.requestInStream(url, opts).then((code: number) => {
      status = code;
      if (code < 200 || code >= 300) {
        if (!finished) {
          finished = true;
          req.destroy();
          resolve(code);
        }
      }
    }).catch((e: Error) => {
      if (!finished) {
        finished = true;
        req.destroy();
        reject(new Error(e.message));
      }
    });
  });
}
