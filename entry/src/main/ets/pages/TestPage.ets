import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import { router } from '@kit.ArkUI';
import http from '@ohos.net.http';

// 导入服务
import { ApiService, AuthService, HistoryService } from '../services';
import {
  ChatMessage,
  Phq8StartResponse,
  Phq8AnswerResponse,
  AssessmentRecord,
  getDepressionLevel,
  FusionPredictCompatibleResponse,
} from '../models/Types';

// 导入组件
import {
  TextTestComponent,
  ImageUploadComponent,
  AudioRecordComponent,
  ResultComponent
} from '../components';

/**
 * 抑郁检测主页面
 * 整合PHQ-8文本问卷、图像采集、语音采集和综合评估结果
 */
@Entry
@Component
struct TestPage {

  private context: common.Context | null = null;
  private api: ApiService | null = null;
  private authService: AuthService | null = null;
  private historyService: HistoryService | null = null;

  // ===================== 页面状态 =====================
  @State currentStep: number = 0; // 0=文本, 1=图像, 2=语音, 3=结果

  @State messageList: ChatMessage[] = [];
  @State messageId: number = 0;
  @State userInputText: string = '';
  @State progress: string = '0/8';
  @State finalScore: number = 0;
  @State isDepressed: boolean = false;
  @State aiSummary: string = '';
  private buildRequestHeaders(): Record<string, string> {
    const headers: Record<string, string> = {
      'Content-Type': 'application/json'
    };

    let token = this.authService?.getToken() || '';
    if (!token && this.api) {
      token = this.api.getToken();
      if (token) {
        console.log('[TestPage] ℹ️ authService无token, 从ApiService获取到fallback token');
      }
    }

    if (token && token.length > 0) {
      headers['Authorization'] = `Bearer ${token}`;
      console.log(`[TestPage] ✅ Authorization header 已添加, token长度: ${token.length}, 来源: ${this.authService?.getToken() ? 'authService' : 'apiService(fallback)'}`);
    } else {
      console.warn('[TestPage] ⚠️ Token 为空（双源均未找到），请求将不带认证信息');
      console.warn(`[TestPage]   authService存在: ${!!this.authService}, currentUser: ${!!this.authService?.getCurrentUser() ? JSON.stringify(this.authService!.getCurrentUser()) : 'null'}`);
      console.warn(`[TestPage]   apiService存在: ${!!this.api}, apiToken: "${this.api?.getToken()}"`);
    }

    return headers;
  }

  aboutToAppear(): void {
    this.context = getContext(this);

    const storedApi = AppStorage.get<ApiService>('apiService');
    const storedAuth = AppStorage.get<AuthService>('authService');
    const storedHistory = AppStorage.get<HistoryService>('historyService');

    if (storedApi && storedAuth && storedHistory) {
      this.api = storedApi;
      this.authService = storedAuth;
      this.historyService = storedHistory;
      console.log('[TestPage] 从 AppStorage 获取服务实例');
      console.log(`[TestPage] 获取时 authService.currentUser: ${this.authService?.getCurrentUser() ? '有值' : 'null'}`);
      console.log(`[TestPage] 获取时 authService.isLoggedIn(): ${this.authService?.isLoggedIn()}`);
    } else {
      const baseUrl = 'http://10.67.44.97:5000/api';
      this.api = new ApiService(baseUrl);
      this.authService = new AuthService(this.api);
      this.historyService = new HistoryService(this.api);
      AppStorage.setOrCreate('apiService', this.api);
      AppStorage.setOrCreate('authService', this.authService);
      AppStorage.setOrCreate('historyService', this.historyService);
      console.warn('[TestPage] AppStorage 无服务实例，已创建（无登录态）');
    }

    Promise.all([
      this.authService!.init(this.context),
      this.historyService!.init(this.context)
    ]).then(() => {
      console.log('[TestPage] 服务初始化完成');
      console.log(`[TestPage] 初始化后 authService.currentUser: ${this.authService?.getCurrentUser() ? JSON.stringify(this.authService!.getCurrentUser()) : 'null'}`);
      console.log(`[TestPage] 初始化后 authService.getToken(): "${this.authService?.getToken()}"`);
    }).catch((e: Error) => {
      console.error('[TestPage] 服务初始化失败:', e);
    });

    this.resetAndStart();
  }

  /** 重置后端状态并开始评估 */
  private async resetAndStart(): Promise<void> {
    if (!this.api) return;

    console.log('[TestPage] === 调用 /api/reset 重置后端状态 ===');
    try {
      const headers = this.buildRequestHeaders();
      const req = http.createHttp();
      await req.request(
        this.api!.getBaseUrl() + '/reset',
        {
          method: http.RequestMethod.POST,
          header: headers,
          extraData: {},
          expectDataType: http.HttpDataType.STRING
        }
      );
      console.log('[TestPage] ✅ 后端状态已重置');
      req.destroy();
    } catch (e) {
      console.warn('[TestPage] ⚠️ /api/reset 失败(不影响继续):', e);
    }
    this.startPhq8Test();
  }

  aboutToDisappear(): void {
    // 组件清理逻辑（如需要可扩展）
  }

  // ===================== PHQ-8 文本流程 =====================

  /** 开始测试 */
  private startPhq8Test(): void {
    if (!this.api) return;

    const req = http.createHttp();
    const headers = this.buildRequestHeaders();
    console.log('[TestPage] 开始PHQ-8测试, headers:', JSON.stringify(headers));

    req.request(
      this.api!.getBaseUrl() + '/phq8/start',
      {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: {},
        expectDataType: http.HttpDataType.STRING
      }
    ).then((res) => {
      if (res.responseCode === 200) {
        const d = JSON.parse(res.result.toString()) as Phq8StartResponse;
        this.messageList.push({
          type: 'ai',
          content: d.data.ai_reply,
          id: this.messageId++
        });
        this.progress = d.data.progress;
      }
    }).catch((error: Error) => {
      console.error('[TestPage] 开始测试失败:', error);
      promptAction.showToast({ message: '连接服务器失败' });
    }).finally(() => req.destroy());
  }

  /** 提交答案 */
  handleSendAnswer(option: string): void {
    const txt = this.userInputText;
    this.messageList.push({
      type: 'user',
      content: option + (txt ? ` | ${txt}` : ''),
      id: this.messageId++
    });
    this.userInputText = '';
    this.submitAnswer(option, txt || '');
  }

  /** 提交答案到后端 */
  private submitAnswer(option: string, freeText: string): void {
    const req = http.createHttp();
    const headers = this.buildRequestHeaders();
    console.log('[TestPage] 提交PHQ-8答案, headers:', JSON.stringify(headers));

    req.request(
      this.api!.getBaseUrl() + '/phq8/answer',
      {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify({ option, free_text: freeText }),
        expectDataType: http.HttpDataType.STRING
      }
    ).then((res) => {
      if (res.responseCode === 200) {
        const d = JSON.parse(res.result.toString()) as Phq8AnswerResponse;
        this.messageList.push({
          type: 'ai',
          content: d.data.ai_reply,
          id: this.messageId++
        });
        this.progress = d.data.progress;

        if (d.data.is_finished) {
          // 文本阶段完成 → 进入图像阶段
          setTimeout(() => { this.currentStep = 1; }, 500);
        }
      }
    }).catch((error: Error) => {
      console.error('[TestPage] 提交答案失败:', error);
      promptAction.showToast({ message: '网络错误，请重试' });
    }).finally(() => req.destroy());
  }

  /** 图像上传完成回调 */
  handleImageUploaded(success: boolean): void {
    // 可以在此添加额外逻辑，如状态更新等
    console.log('[TestPage] 图像上传结果:', success);
  }

  /** 开始综合评估 */
  async handleStartEvaluation(): Promise<void> {
    if (!this.api) return;

    let requestHeaders = this.buildRequestHeaders();
    console.log('[TestPage] === 开始融合评估 ===');
    console.log(`[TestPage] 请求URL: ${this.api!.getBaseUrl()}/fusion/predict`);
    console.log(`[TestPage] 初始请求Headers: ${JSON.stringify(requestHeaders)}`);

    if (!requestHeaders['Authorization']) {
      console.warn('[TestPage] ⚠️ 首次检查无Authorization header，尝试从本地Preferences恢复session...');
      console.warn(`[TestPage] 诊断信息(恢复前):`);
      console.warn(`  - authService 存在: ${!!this.authService}`);
      console.warn(`  - currentUser: ${!!this.authService?.getCurrentUser() ? JSON.stringify(this.authService!.getCurrentUser()) : 'null'}`);
      console.warn(`  - ApiService.token: "${this.api?.getToken()}"`);
      try {
        if (this.context) {
          await this.authService!.init(this.context);
          requestHeaders = this.buildRequestHeaders();
          console.log(`[TestPage] 恢复后 Headers: ${JSON.stringify(requestHeaders)}`);

          if (requestHeaders['Authorization']) {
            console.log('[TestPage] ✅ Session恢复成功！已获取到有效token');
          } else {
            console.warn('[TestPage] ⚠️ Session恢复失败，Preferences中可能无有效登录数据');
            console.warn(`[TestPage] 诊断信息(恢复后): currentUser=${!!this.authService?.getCurrentUser()}, token="${this.authService?.getToken()}"`);
          }
        } else {
          console.warn('[TestPage] ⚠️ Context为null，无法恢复session');
        }
      } catch (e) {
        console.error('[TestPage] Session恢复异常:', e);
      }
    }

    promptAction.showToast({ message: '正在生成综合评估...' });

    const req = http.createHttp();
    try {
      const res = await req.request(
        this.api!.getBaseUrl() + '/fusion/predict',
        {
          method: http.RequestMethod.POST,
          header: requestHeaders,
          extraData: {},
          expectDataType: http.HttpDataType.STRING
        }
      );
      console.log(`[TestPage] 融合评估响应状态码: ${res.responseCode}`);

      if (res.responseCode === 200) {
        const resultStr = res.result.toString();
        console.log(`[TestPage] 响应内容(前500字符): ${resultStr.substring(0, 500)}`);
        const response = JSON.parse(resultStr) as FusionPredictCompatibleResponse;

        let phqScore = 0;
        let isDepressed = false;
        let summary = '';

        if (response && typeof response === 'object') {
          if (response.code === 200 && response.data && typeof response.data === 'object') {
            phqScore = Number(response.data.phq_score) || 0;
            isDepressed = Boolean(response.data.is_depressed);
            summary = response.data.ai_summary || '';

            if (response.data.saved) {
              console.log(`[TestPage] ✅ 后端已自动保存记录, record_id: ${response.data.record_id}`);
            } else {
              console.warn('[TestPage] ⚠️ 后端未自动保存记录（无token或后端保存失败），已使用本地缓存作为备份');
            }
          }
          else if (typeof response.phq_score === 'number') {
            phqScore = response.phq_score;
            isDepressed = Boolean(response.is_depressed);
            summary = response.ai_summary || '';
          }
        }

        this.finalScore = phqScore;
        this.isDepressed = isDepressed;
        this.aiSummary = summary;
        this.currentStep = 3;

        if (this.historyService) {
          const record: AssessmentRecord = {
            user_id: this.authService?.getCurrentUser()?.userId || 0,
            timestamp: new Date().toISOString(),
            phq_score: phqScore,
            is_depressed: isDepressed,
            has_visual: true,
            has_audio: true,
            ai_summary: summary,
            depression_level: getDepressionLevel(phqScore)
          };
          await this.historyService.saveRecordLocally(record);
        }

        promptAction.showToast({ message: '评估完成' });
      } else {
        console.error(`[TestPage] 融合评估失败, HTTP状态码: ${res.responseCode}, 响应: ${res.result}`);
        promptAction.showToast({ message: '评估失败，请重试' });
      }
    } catch (error) {
      console.error('[TestPage] 综合评估异常:', error);
      promptAction.showToast({ message: '评估失败：网络错误' });
    } finally {
      req.destroy();
    }
  }

  // ===================== 页面导航操作 =====================

  /** 重新开始评估 */
  async handleRestart(): Promise<void> {
    this.currentStep = 0;
    this.messageList = [];
    this.messageId = 0;
    this.userInputText = '';
    this.finalScore = 0;
    this.isDepressed = false;
    this.aiSummary = '';
    this.progress = '0/8';
    await this.resetAndStart();
  }

  /** 跳转到历史记录页 */
  handleViewHistory(): void {
    router.pushUrl({ url: 'pages/HistoryPage' });
  }

  // ===================== UI渲染 =====================

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text("抑郁检测")
          .fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor('#333');

        Blank();

        // 历史记录入口
        Text("📋 历史")
          .fontSize(15)
          .fontColor('#2E7DFF')
          .onClick(() => {
            this.handleViewHistory();
          })
      }
      .width('100%')
      .padding(15)
      .alignItems(VerticalAlign.Center);

      // 步骤指示器（Tab栏）
      Row() {
        this.buildStepTab("文本", 0, '#4CAF50');
        this.buildStepTab("表情", 1, '#FF9800');
        this.buildStepTab("语音", 2, '#2196F3');
        this.buildStepTab("结果", 3, '#9C27B0');
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceAround)
      .margin({ bottom: 10 })
      .padding(10)
      .backgroundColor('#FAFAFA')
      .borderRadius(12)
      .margin({ left: 12, right: 12 });

      // 根据当前步骤显示不同内容
      if (this.currentStep === 0) {
        // ===== 文本问答步骤 =====
        TextTestComponent({
          messageList: this.messageList,
          progress: this.progress,
          userInputText: $userInputText,
          isTextFinished: this.currentStep >= 1,
          onAnswer: (option: string) => this.handleSendAnswer(option)
        })
          .layoutWeight(1);

      } else if (this.currentStep === 1) {
        // ===== 图像采集步骤 =====
        ImageUploadComponent({
          baseUrl: this.api?.getBaseUrl() || '',
          isTextFinished: true,
          showImagePage: true,
          showAudioPage: false,
          onImageUploaded: (success: boolean) => this.handleImageUploaded(success),
          onNextStep: () => { this.currentStep = 2; }
        })
          .layoutWeight(1);

      } else if (this.currentStep === 2) {
        // ===== 语音采集步骤 =====
        AudioRecordComponent({
          baseUrl: this.api?.getBaseUrl() || '',
          showAudioPage: true,
          allFinished: false,
          onStartEvaluation: () => this.handleStartEvaluation()
        })
          .layoutWeight(1);

      } else {
        // ===== 结果展示步骤 =====
        ResultComponent({
          finalScore: this.finalScore,
          isDepressed: this.isDepressed,
          aiSummary: this.aiSummary,
          onRestart: () => this.handleRestart(),
          onViewHistory: () => this.handleViewHistory()
        })
          .layoutWeight(1);
      }
    }
    .width('100%').height('100%')
    .backgroundColor('#fff');
  }

  /**
   * 构建单个步骤标签
   */
  @Builder buildStepTab(label: string, stepIndex: number, activeColor: string) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.currentStep >= stepIndex ? activeColor : '#999')
        .backgroundColor(this.currentStep === stepIndex ? `${activeColor}20` : 'transparent')
        .padding({ left: 16, right: 16, top: 6, bottom: 6 })
        .borderRadius(15);

      if (this.currentStep > stepIndex) {
        Text("✓")
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(activeColor);
      }
    }.onClick(() => {
      if (stepIndex === this.currentStep + 1 && this.canAdvanceToStep(stepIndex)) {
        this.currentStep = stepIndex;
      }
    });
  }

  private canAdvanceToStep(targetStep: number): boolean {
    switch (targetStep) {
      case 1:
        return this.progress === '8/8';
      case 2:
        return true;
      case 3:
        return this.finalScore > 0;
      default:
        return false;
    }
  }
}
