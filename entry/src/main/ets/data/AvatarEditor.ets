import { fileIo as fs } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';
import { AuthStore } from '../auth/AuthStore';
import { ProfileApi } from './ProfileApi';

/** 头像选图 → 压缩 → 上传 Supabase → 写 profiles → 本地缓存（对应 Android AvatarEditor） */
export class AvatarEditor {
  /** 读相册选中的图，等比缩到最长边 512px 后转 JPEG base64 */
  static async encode(uri: string, maxSide: number = 512): Promise<string> {
    const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    try {
      const src = image.createImageSource(file.fd);
      try {
        const info = await src.getImageInfo();
        const w = info.size.width;
        const h = info.size.height;
        if (w <= 0 || h <= 0) {
          throw new Error('无法读取图片');
        }
        const scale = Math.min(1, maxSide / Math.max(w, h));
        const tw = Math.max(1, Math.round(w * scale));
        const th = Math.max(1, Math.round(h * scale));
        const opts: image.DecodingOptions = {
          desiredSize: { width: tw, height: th }
        };
        const pm = await src.createPixelMap(opts);
        try {
          const packer = image.createImagePacker();
          try {
            const packOpts: image.PackingOption = { format: 'image/jpeg', quality: 82 };
            const data = await packer.packToData(pm, packOpts);
            const helper = new util.Base64Helper();
            return helper.encodeToStringSync(new Uint8Array(data));
          } finally {
            packer.release();
          }
        } finally {
          pm.release();
        }
      } finally {
        src.release();
      }
    } finally {
      fs.closeSync(file);
    }
  }

  /** 上传并保存：上传 avatars bucket → profiles 表 → 本地缓存 avatar URL */
  static async uploadAndSave(base64: string, ownerId: string, displayName: string): Promise<string> {
    const url = await ProfileApi.uploadAvatar(base64, 'image/jpeg', ownerId);
    await ProfileApi.save(ownerId, displayName, url);
    AuthStore.setAvatarUrl(url);
    return url;
  }

  /** 恢复默认头像：服务端 avatar_url 置空，本地缓存同步清空 */
  static async clear(ownerId: string, displayName: string): Promise<void> {
    await ProfileApi.save(ownerId, displayName, '');
    AuthStore.setAvatarUrl('');
  }
}
