import { getDepressionLevel, getDepressionColor, DepressionLevel } from '../models/Types';

/**
 * 结果展示组件
 * 展示综合评估结果、抑郁分级和AI建议
 */
@Component
export struct ResultComponent {

  @Prop finalScore: number = 0;
  @Prop isDepressed: boolean = false;
  @Prop aiSummary: string = '';
  onRestart: () => void = () => {};
  onViewHistory: () => void = () => {};

  private get level(): DepressionLevel {
    return getDepressionLevel(this.finalScore);
  }

  private get levelColor(): string {
    return getDepressionColor(this.level);
  }

  /** 根据分数获取建议文字 */
  private get suggestionText(): string {
    if (this.finalScore >= 20) {
      return '建议尽快寻求专业心理医生的帮助，可能需要药物治疗配合心理咨询';
    } else if (this.finalScore >= 15) {
      return '建议咨询专业心理医生，进行系统评估和治疗';
    } else if (this.finalScore >= 10) {
      return '建议关注自身情绪状态，可考虑寻求专业心理咨询';
    } else if (this.finalScore >= 5) {
      return '情绪略有波动，注意休息放松，多与亲友交流';
    } else {
      return '当前心理状态良好，继续保持健康的生活方式';
    }
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        // 标题
        Text("🧠 综合评估完成")
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor("#2E7DFF");

        // 分数仪表盘区域（简化版圆环）
        Stack({ alignContent: Alignment.Center }) {
          // 外圈背景
          Circle()
            .width(180)
            .height(180)
            .fill('#F0F0F0');

          // 进度弧（使用不同颜色表示严重程度）
          Circle()
            .width(180)
            .height(180)
            .fill('transparent')
            .stroke(this.levelColor)
            .strokeWidth(12)
            .strokeDashArray([Math.min(this.finalScore * 9, 27 * 4), 27 * 4 - Math.min(this.finalScore * 9, 27 * 4)]);

          Column({ space: 6 }) {
            Text(`${this.finalScore.toFixed(1)}`)
              .fontSize(42)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.levelColor);
            Text('/ 27')
              .fontSize(14)
              .fontColor('#999');
          }
        }.margin({ top: 10, bottom: 10 });

        // 抑郁等级标签
        Row() {
          Text(this.level)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#fff')
            .backgroundColor(this.levelColor)
            .borderRadius(20)
            .padding({ left: 25, right: 25, top: 8, bottom: 8 });
        }

        // 判定结果
        Text(`判定结果：${this.isDepressed ? '存在抑郁倾向' : '无抑郁风险'}`)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDepressed ? '#E53935' : '#2E7D32');

        // AI总结/建议（如果有）
        if (this.aiSummary && this.aiSummary.length > 0) {
          Divider().margin({ top: 5, bottom: 10 }).color('#E0E0E0');

          Text("💡 AI 分析建议")
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')
            .alignSelf(ItemAlign.Start)
            .margin({ left: 15 });

          Text(this.aiSummary)
            .fontSize(14)
            .lineHeight(22)
            .fontColor('#555')
            .textAlign(TextAlign.Start)
            .padding(12)
            .backgroundColor('#FAFAFA')
            .borderRadius(10)
            .margin({ left: 12, right: 12 })
            .width('90%');
        }

        // 健康建议
        Divider().margin({ top: 5, bottom: 5 }).color('#E0E0E0');

        Text("📋 建议措施")
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333');

        Text(this.suggestionText)
          .fontSize(14)
          .lineHeight(21)
          .fontColor('#666')
          .textAlign(TextAlign.Start)
          .padding(12)
          .backgroundColor('#FFF8E1')
          .borderRadius(10)
          .width('90%');

        // 操作按钮组
        Flex({
          direction: FlexDirection.Row,
          justifyContent: FlexAlign.SpaceAround,
          alignItems: ItemAlign.Center,
          wrap: FlexWrap.Wrap
        }) {
          Button("查看历史记录")
            .height(45).fontSize(15)
            .backgroundColor("#409DFF")
            .borderRadius(22)
            .onClick(() => this.onViewHistory());

          Button("重新评估")
            .height(45).fontSize(15)
            .backgroundColor("#757575")
            .borderRadius(22)
            .margin({ left: 10 })
            .onClick(() => this.onRestart());
        }.margin({ top: 20 }).width('85%');

      }
      .width('100%').padding({ top: 20, bottom: 30 })
    }
    .scrollable(ScrollDirection.Vertical)
    .layoutWeight(1)
    .width('100%');
  }
}
