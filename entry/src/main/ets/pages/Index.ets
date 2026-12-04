import { common } from '@kit.AbilityKit';
import { BgmPlayer, BgmState } from '../common/BgmPlayer';

interface Couplet {
  up: string;
  down: string;
  h: string;
}

const COUPLETS: Couplet[] = [
  { up: '奋蹄追晓日', down: '昂首笑春风', h: '一马当先' },
  { up: '新春方上马', down: '福气正接龙', h: '福运相承' },
  { up: '紫燕裁春至', down: '青骢逐梦飞', h: '春和景明' },
  { up: '九州和至上', down: '一马勇当先', h: '和谐至上' },
  { up: '龙舞云天阔', down: '马追日月新', h: '万象更新' },
  { up: '春风催马步', down: '旭日耀鹏程', h: '前程似锦' },
  { up: '国梦欣催千里马', down: '春风正染万家梅', h: '盛世欢歌' },
  { up: '马踏祥云驮福至', down: '花开盛世报春来', h: '马到成功' },
  { up: '爆竹一声催骏马', down: '梅花万朵接春风', h: '迎春接福' },
  { up: '马蹄踏雪千家福', down: '燕尾裁春万象新', h: '万象更新' },
  { up: '紫燕衔春千里绿', down: '赤驹送福万家红', h: '家安福至' },
  { up: '天增岁月人增寿', down: '春满乾坤福满门', h: '福寿满堂' },
  { up: '家兴人顺年年好', down: '福旺财旺步步高', h: '步步高升' },
  { up: '和风拂面千山秀', down: '瑞气盈门万事兴', h: '万事兴隆' },
  { up: '红梅傲雪辞旧岁', down: '绿柳扶风迎新春', h: '春回大地' },
  { up: '五湖四海皆春色', down: '万水千山尽得辉', h: '锦绣河山' }
];

/** 单联竖排条：逐字自上而下排列，字号随字数收缩，超高可滚动 */
@Component
struct VerticalStrip {
  @Prop text: string = '';
  @Prop side: string = '';

  private stripFontSize(): number {
    const len: number = this.text.length;
    if (len >= 7) {
      return 22;
    }
    if (len >= 5) {
      return 24;
    }
    return 26;
  }

  build() {
    Column({ space: 10 }) {
      Scroll() {
        Column({ space: 12 }) {
          ForEach(this.text.split(''), (ch: string, idx: number) => {
            Text(ch)
              .fontSize(this.stripFontSize())
              .fontColor('#e8333d')
              .fontWeight(FontWeight.Medium)
              .fontFamily('KaiTi')
          }, (ch: string, idx: number) => `${idx}-${ch}`)
        }
        .width(104)
        .padding({ top: 22, bottom: 22 })
      }
      .width(104)
      .height('100%')
      .scrollBar(BarState.Off)
      .border({ width: 1, color: '#7a1418', radius: 12 })
      .linearGradient({
        angle: 180,
        colors: [['#130708', 0], ['#0b0505', 1]]
      })
      .shadow({ radius: 24, color: '#00000080', offsetY: 8 })

      Text(this.side)
        .fontSize(11)
        .letterSpacing(4)
        .fontColor('#6b3034')
        .margin({ top: 10 })
    }
  }
}

@Entry
@Component
struct Index {
  @State cur: number = 4;
  @State bgmState: BgmState = 'idle';
  @StorageLink('topSafe') topSafe: number = 0;
  @StorageLink('bottomSafe') bottomSafe: number = 0;
  private bgm: BgmPlayer | null = null;
  private ctx: common.UIAbilityContext | null = null;
  private readonly bgmFdName: string = 'audio/bgm-01.wav';

  aboutToAppear(): void {
    this.ctx = getContext(this) as common.UIAbilityContext;
    this.setupBgm();
  }

  private async setupBgm(): Promise<void> {
    try {
      const fd = await this.ctx!.resourceManager.getRawFd(this.bgmFdName);
      this.bgm = new BgmPlayer({ fd: fd.fd, offset: fd.offset, length: fd.length });
      this.bgm.onState = (s: BgmState) => {
        this.bgmState = s;
      };
      await this.bgm.start();
    } catch (err) {
      this.bgmState = 'error';
    }
  }

  aboutToDisappear(): void {
    this.bgm?.release();
    this.bgm = null;
    if (this.ctx) {
      this.ctx.resourceManager.closeRawFd(this.bgmFdName).catch(() => {
        // 忽略重复关闭
      });
    }
  }

  private toggleBgm(): void {
    this.bgm?.toggle();
  }

  private next(): void {
    let n: number = this.cur;
    do {
      n = Math.floor(Math.random() * COUPLETS.length);
    } while (n === this.cur && COUPLETS.length > 1);
    this.cur = n;
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column({ space: 0 }) {
        // 顶部标题（叠加顶部安全区）
        Column({ space: 6 }) {
          Text('门联大全')
            .fontSize(20)
            .letterSpacing(8)
            .textIndent(8)
            .fontColor('#ff4d57')
            .fontWeight(FontWeight.Bold)
          Text('黑底朱红 · 新春纳福')
            .fontSize(12)
            .letterSpacing(4)
            .fontColor('#6b3034')
        }
        .margin({ top: 26 + this.topSafe, bottom: 18 })

        // 横批
        Text(COUPLETS[this.cur].h)
          .fontSize(30)
          .letterSpacing(10)
          .textIndent(10)
          .fontColor('#f5c26b')
          .fontWeight(FontWeight.Bold)
          .fontFamily('KaiTi')
          .padding({ left: 26, right: 26, top: 12, bottom: 12 })
          .border({ width: 1, color: '#f5c26b', radius: 10 })
          .backgroundColor('#150a06')

        // 上下联：上联居右、下联居左
        Row({ space: 26 }) {
          VerticalStrip({ text: COUPLETS[this.cur].down, side: '下 联' })
          VerticalStrip({ text: COUPLETS[this.cur].up, side: '上 联' })
        }
        .justifyContent(FlexAlign.Center)
        .margin({ top: 26 })
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .padding({ left: 30, right: 30 })

      // 右上角音乐开关（叠加顶部安全区）
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 6 }) {
          Text(this.bgmState === 'playing' ? '♪' : '♪̸')
            .fontSize(16)
            .fontColor(this.bgmState === 'playing' ? '#f5c26b' : '#6b3034')
          Text(this.bgmState === 'playing' ? '音乐开' : '音乐关')
            .fontSize(12)
            .letterSpacing(1)
            .fontColor(this.bgmState === 'playing' ? '#f5c26b' : '#6b3034')
        }
      }
      .padding({ left: 14, right: 14, top: 10, bottom: 10 })
      .border({ width: 1, color: '#7a1418', radius: 18 })
      .backgroundColor('#150a06')
      .position({ top: 26 + this.topSafe, right: 22 })
      .onClick(() => this.toggleBgm())

      // 底部计数（居中，叠加底部安全区）
      Text(`第 ${this.cur + 1} / ${COUPLETS.length} 副`)
        .fontSize(11)
        .letterSpacing(4)
        .fontColor('#6b3034')
        .alignSelf(ItemAlign.Center)
        .margin({ bottom: 34 + this.bottomSafe })

      // 右下角「换一副」（叠加底部安全区）
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 8 }) {
          Text('●')
            .fontSize(9)
            .fontColor('#f5c26b')
          Text('换一副')
            .fontSize(16)
            .letterSpacing(2)
            .fontColor('#ffffff')
        }
      }
      .padding({ left: 22, right: 22, top: 14, bottom: 14 })
      .linearGradient({
        angle: 135,
        colors: [['#d4171f', 0], ['#a80f16', 1]]
      })
      .shadow({ radius: 26, color: '#d4171f6b', offsetY: 10 })
      .margin({ right: 22, bottom: 30 + this.bottomSafe })
      .onClick(() => this.next())
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#060606')
  }
}
