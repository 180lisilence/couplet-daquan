import { media } from '@kit.MediaKit';
import { BusinessError } from '@kit.BasicServicesKit';

/** BGM 播放状态：空闲 / 播放中 / 暂停 / 出错降级 */
export type BgmState = 'idle' | 'playing' | 'paused' | 'error';

/**
 * 本地 rawfile 背景音乐封装（AVPlayer + fdSrc）。
 * - 纯本地播放，不申请网络权限；
 * - loop 循环；进页自动起播，按钮暂停/继续；退页释放；
 * - 素材缺失或解码失败时静默降级为 error 态，不崩溃。
 */
export class BgmPlayer {
  private player: media.AVPlayer | null = null;
  private fd: media.AVFileDescriptor;
  private inited: boolean = false;
  private state: BgmState = 'idle';
  onState?: (state: BgmState) => void;

  constructor(fd: media.AVFileDescriptor) {
    this.fd = fd;
  }

  private emit(state: BgmState): void {
    this.state = state;
    if (this.onState) {
      this.onState(state);
    }
  }

  private async ensure(): Promise<media.AVPlayer> {
    if (this.player) {
      return this.player;
    }
    const p: media.AVPlayer = await media.createAVPlayer();
    p.on('stateChange', (state: string) => {
      if (state === 'prepared') {
        p.loop = true;
        p.play();
        this.emit('playing');
      } else if (state === 'playing') {
        this.emit('playing');
      } else if (state === 'paused') {
        this.emit('paused');
      } else if (state === 'error') {
        this.emit('error');
      }
    });
    p.on('error', (_err: BusinessError) => {
      this.emit('error');
    });
    this.player = p;
    return p;
  }

  /** 起播：首次走 fdSrc→prepare→prepared 回调内播放；已暂停则继续 */
  async start(): Promise<void> {
    try {
      const p: media.AVPlayer = await this.ensure();
      if (!this.inited) {
        p.fdSrc = this.fd;
        this.inited = true;
        await p.prepare();
      } else {
        p.play();
      }
    } catch (err) {
      this.emit('error');
    }
  }

  /** 播放中暂停，否则继续 */
  toggle(): void {
    if (!this.player) {
      this.start();
      return;
    }
    try {
      if (this.state === 'playing') {
        this.player.pause();
      } else {
        this.player.play();
      }
    } catch (err) {
      this.emit('error');
    }
  }

  /** 释放播放器与资源；fd 由调用方在播放器 released 后关闭 */
  release(): void {
    const p: media.AVPlayer | null = this.player;
    this.player = null;
    this.inited = false;
    this.emit('idle');
    if (p) {
      p.stop().catch(() => {
        // 忽略重复 stop
      });
      p.release().catch(() => {
        // 忽略重复 release
      });
    }
  }
}
