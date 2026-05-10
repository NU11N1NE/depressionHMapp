import { router } from '@kit.ArkUI';
import promptAction from '@ohos.promptAction';
import { HistoryService } from '../services/HistoryService';
import { AssessmentRecord, getDepressionColor, getDepressionLevel } from '../models/Types';

/**
 * 历史记录页面
 * 展示用户的历史评估记录列表，支持查看详情和删除
 */
@Entry
@Component
struct HistoryPage {

  @State recordList: AssessmentRecord[] = [];
  @State isLoading: boolean = true;
  @State isEmpty: boolean = false;
  @State showDeleteDialog: boolean = false;
  @State selectedRecordId: number | null = null;

  private historyService: HistoryService | null = null;

  aboutToAppear(): void {
    const stored = AppStorage.get<HistoryService>('historyService');
    this.historyService = stored ?? null;
    if (this.historyService) {
      this.loadHistory();
    } else {
      // 无法获取服务实例，显示空状态
      this.recordList = [];
      this.isLoading = false;
      this.isEmpty = true;
      console.warn('[HistoryPage] historyService未找到，请先进入TestPage初始化');
    }
  }

  // ===================== 数据操作 =====================

  /** 加载历史记录 */
  private async loadHistory(): Promise<void> {
    this.isLoading = true;
    try {
      const records = await this.historyService!.fetchHistoryList(1, 50);
      this.recordList = records;
      this.isEmpty = records.length === 0;
    } catch (e) {
      console.error('[HistoryPage] 加载历史失败:', e);
      // 降级：显示本地缓存
      this.recordList = this.historyService!.getLocalCache() || [];
      this.isEmpty = this.recordList.length === 0;
    }
    this.isLoading = false;
  }

  /** 确认删除记录 */
  confirmDelete(recordId: number): void {
    this.selectedRecordId = recordId;
    this.showDeleteDialog = true;
  }

  /** 执行删除操作 */
  async executeDelete(): Promise<void> {
    if (!this.selectedRecordId || !this.historyService) return;

    const success = await this.historyService.deleteRecord(this.selectedRecordId);
    if (success) {
      promptAction.showToast({ message: '记录已删除' });
      this.loadHistory(); // 刷新列表
    }
    this.showDeleteDialog = false;
    this.selectedRecordId = null;
  }

  /** 返回上一页 */
  goBack(): void {
    router.back();
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: 0 }) {
        // ===== 顶部导航栏 =====
        Row() {
          Text("← 返回")
            .fontSize(16)
            .fontColor('#2E7DFF')
            .onClick(() => {
              this.goBack();
            });

          Text("检测历史")
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')
            .layoutWeight(1)
            .textAlign(TextAlign.Center);
          Text("刷新")
            .fontSize(14)
            .fontColor('#2E7DFF')
            .onClick(() => {
              this.loadHistory();
            });
        }
        .width('100%')
        .height(50)
        .padding({ left: 15, right: 15 })
        .alignItems(VerticalAlign.Center);

        Divider().color('#EEEEEE');

        // ===== 内容区域 =====
        if (this.isLoading) {
          // Loading状态
          Column({ space: 15 }) {
            LoadingProgress().width(45).height(45).color('#2E7DFF');
            Text('加载中...')
              .fontSize(15).fontColor('#999');
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center);
        } else if (this.isEmpty) {
          // 空状态
          Column({ space: 15 }) {
            Text("📋")
              .fontSize(60);
            Text("暂无检测记录")
              .fontSize(18)
              .fontColor('#666');
            Text("完成一次评估后，记录将在此处显示")
              .fontSize(13)
              .fontColor('#BBB');

            Button("开始检测")
              .width(150)
              .height(42)
              .backgroundColor('#2E7DFF')
              .borderRadius(21)
              .margin({ top: 10 })
              .onClick(() => this.goBack());
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center);
        } else {
          // 记录列表
          List({ space: 12 }) {
            ForEach(this.recordList, (record: AssessmentRecord, index: number) => {
              ListItem() {
                this.buildRecordCard(record, index);
              }
            }, (record: AssessmentRecord, index: number) =>
            `${record.id ?? index}_${record.timestamp ?? index}`
            );
          }
          .layoutWeight(1)
          .width('100%')
          .padding(12)
          .edgeEffect(EdgeEffect.Spring);
        }

        // ===== 底部统计 =====
        if (!this.isEmpty && !this.isLoading) {
          Row() {
            Text(`共 ${this.recordList.length} 条记录`)
              .fontSize(13)
              .fontColor('#999');
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding(8);
        }
      }
      .width('100%').height('100%')
      .backgroundColor('#fff');

      // 删除确认弹窗
      if (this.showDeleteDialog) {
        this.buildDeleteConfirmDialog();
      }
    }.width('100%').height('100%');
  }

  /**
   * 构建单条记录卡片
   */
  @Builder buildRecordCard(record: AssessmentRecord, index: number) {
    Row() {
      // 左侧序号 + 分数指示
      Column({ space: 4 }) {
        Text(`${index + 1}`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff')
          .width(36).height(36)
          .borderRadius(18)
          .backgroundColor(getDepressionColor(getDepressionLevel(record.phq_score)))
          .textAlign(TextAlign.Center);

        Text(this.formatDate(record.timestamp))
          .fontSize(11)
          .fontColor('#AAA')
          .margin({ top: 4 });
      }.alignItems(HorizontalAlign.Center).width(60);

      // 中间内容区
      Column({ space: 6 }) {
        // 抑郁等级标签
        Row({ space: 6 }) {
          Text(record.depression_level)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(getDepressionColor(getDepressionLevel(record.phq_score)));

          if (record.is_depressed) {
            Text("需关注")
              .fontSize(11)
              .fontColor('#FFF')
              .backgroundColor('#FF5722')
              .borderRadius(8)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .margin({ left: 5 });
          }
        }

        // 分数
        Text(`PHQ-9分数: ${record.phq_score}`)
          .fontSize(13)
          .fontColor('#555');

        // 模态标记
        Row({ space: 4 }) {
          if (record.has_visual) {
            Text("📷").fontSize(14);
          }
          if (record.has_audio) {
            Text("🎤").fontSize(14);
          }
          Text(` ${record.has_visual ? '' : '无图像 '}${record.has_audio ? '' : '无音频'}`)
            .fontSize(11)
            .fontColor('#CCC');
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 });

      // 右侧操作按钮（删除）
      Button("✕")
        .width(32).height(32)
        .fontSize(16)
        .backgroundColor('#FEE')
        .fontColor('#C00')
        .borderRadius(16)
        .margin({ left: 5 })
        .onClick(() => {
          if (record.id) {
            this.confirmDelete(record.id!);
          }
        });
    }
    .width('100%').height(90)
    .backgroundColor('#FAFAFA')
    .borderRadius(12)
    .padding(12)
    .alignItems(VerticalAlign.Center)
    .shadow({
      radius: 3,
      color: '#0000000D',
      offsetY: 1
    });
  }

  /**
   * 删除确认弹窗构建器
   */
  @Builder buildDeleteConfirmDialog() {
    Column({ space: 20 }) {
      Text("⚠️")
        .fontSize(48);

      Text("确定要删除这条记录吗？")
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor('#333');

      Text("此操作不可撤销")
        .fontSize(13)
        .fontColor('#999');

      Flex({ justifyContent: FlexAlign.SpaceAround }) {
        Button("取消")
          .width(120).height(40)
          .fontSize(15)
          .backgroundColor('#EEE')
          .fontColor('#666')
          .borderRadius(20)
          .onClick(() => { this.showDeleteDialog = false; });

        Button("确认删除")
          .width(120).height(40)
          .fontSize(15)
          .backgroundColor('#E53935')
          .fontColor('#fff')
          .borderRadius(20)
          .onClick(async () => await this.executeDelete());
      }.width('85%');
    }
    .width('80%')
    .backgroundColor('#fff')
    .borderRadius(16)
    .shadow({ radius: 20, color: '#40000000', offsetX: 0, offsetY: 5 })
    .padding(30)
    .alignItems(HorizontalAlign.Center);
  }

  // ===================== 工具方法 =====================

  /** 格式化时间戳为易读格式 */
  private formatDate(isoString: string): string {
    try {
      const date = new Date(isoString);
      if (isNaN(date.getTime())) return isoString.substring(0, 16) || '--';
      const month = String(date.getMonth() + 1).padStart(2, '0');
      const day = String(date.getDate()).padStart(2, '0');
      const hour = String(date.getHours()).padStart(2, '0');
      const minute = String(date.getMinutes()).padStart(2, '0');
      return `${month}-${day} ${hour}:${minute}`;
    } catch (_) {
      return isoString?.substring(0, 16) || '--';
    }
  }
}
