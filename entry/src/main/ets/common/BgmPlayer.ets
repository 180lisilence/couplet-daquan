import { media } from '@kit.MediaKit';
import { BusinessError } from '@kit.BasicServicesKit';

/** BGM 播放状态：空闲 / 播放中 / 暂停 / 出错降级 */
export type BgmState = 'idle' | 'playing' | 'paused' | 'error';

/**
 * 本地 rawfile 背景音乐封装（AVPlayer + fdSrc）。
 * - 纯本地播放，不申请网络权限；
 * - loop 循环；进页自动起播，按钮暂停/继续；退页释放；
 * - 素材缺失或解码失败时静默降级为 error 态，不崩溃。
 *
 * 时序说明：fdSrc 赋值与 prepare 在适配层是异步入队的，
 * 「赋值后立即 prepare」会出现 prepare 先于数据源落库、状态机拒绝 prepare
 * （current state is not stopped or initialized）。这里改为状态机回调驱动：
 * fdSrc 落库进入 initialized 后再 prepare，prepared 回调内再 loop + play，
 * 全程由状态回调串行衔接，不依赖调用方的入队顺序。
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
      switch (state) {
        case 'initialized':
          // 数据源已落库，此时状态机才允许 prepare
          p.prepare().catch(() => this.emit('error'));
          break;
        case 'prepared':
          p.loop = true;
          p.play();
          this.emit('playing');
          break;
        case 'playing':
          this.emit('playing');
          break;
        case 'paused':
          this.emit('paused');
          break;
        case 'stopped':
          this.emit('idle');
          break;
        case 'error':
          this.emit('error');
          break;
        default:
          break;
      }
    });
    p.on('error', (_err: BusinessError) => {
      this.emit('error');
    });
    this.player = p;
    return p;
  }

  /** 起播：首次只挂 fdSrc，等 initialized 回调驱动 prepare；已暂停则继续 */
  async start(): Promise<void> {
    try {
      const p: media.AVPlayer = await this.ensure();
      if (!this.inited) {
        p.fdSrc = this.fd;
        this.inited = true;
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
