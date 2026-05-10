import promptAction from '@ohos.promptAction';
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { ApiService, AuthService } from '../services';
import { LoginRequest, RegisterRequest } from '../models/Types';

/**
 * 登录/注册页面
 * 支持用户登录和账号注册
 */
@Entry
@Component
struct LoginPage {
  @State isLoginMode: boolean = true;  // true=登录, false=注册
  @State username: string = '';
  @State password: string = '';
  @State confirmPassword: string = '';  // 注册确认密码
  @State email: string = '';            // 注册邮箱（可选）
  @State isLoading: boolean = false;
  @State errorMsg: string = '';

  private context: common.Context | null = null;
  private authService: AuthService | null = null;

  aboutToAppear(): void {
    this.context = getContext(this);

    const stored = AppStorage.get<AuthService>('authService');
    const storedApi = AppStorage.get<ApiService>('apiService');
    this.authService = stored ?? null;
    if (!this.authService) {
      const baseUrl = 'http://10.67.44.97:5000/api';
      const api = new ApiService(baseUrl);
      this.authService = new AuthService(api);
      AppStorage.setOrCreate('apiService', api);
      AppStorage.setOrCreate('authService', this.authService);
      console.log('[LoginPage] 自行创建AuthService实例');
    } else {
      console.log('[LoginPage] 从AppStorage获取AuthService实例');
    }

    if (this.context && this.authService) {
      this.authService.init(this.context).then(() => {
        console.log('[LoginPage] AuthService初始化完成, context已设置');
      }).catch((e: Error) => {
        console.warn('[LoginPage] AuthService初始化失败:', e);
      });
    }
  }

  // ===================== 表单提交 =====================

  /** 切换登录/注册模式 */
  toggleMode(): void {
    this.isLoginMode = !this.isLoginMode;
    this.errorMsg = '';
    this.username = '';
    this.password = '';
    this.confirmPassword = '';
    this.email = '';
  }

  /** 执行登录 */
  async doLogin(): Promise<void> {
    if (!this.validateForm()) return;
    this.isLoading = true;
    this.errorMsg = '';

    try {
      const credentials: LoginRequest = {
        username: this.username.trim(),
        password: this.password
      };

      const response = await this.authService!.login(credentials);

      if (response.code === 200) {
        const user = this.authService!.getCurrentUser();
        console.log('[LoginPage] 登录成功后检查 currentUser:', user ? JSON.stringify(user) : 'null');
        console.log('[LoginPage] AppStorage authService token:', this.authService?.getToken() || '(空)');

        if (!user || !user.token) {
          console.error('[LoginPage] ⚠️ 登录成功但 currentUser/token 为空！这是异常情况');
        }

        const displayName = user?.username || '用户';
        promptAction.showToast({ message: `欢迎回来，${displayName}！` });
        router.replaceUrl({ url: 'pages/TestPage' });
      } else {
        this.errorMsg = response.message || '登录失败，请检查用户名和密码';
      }
    } catch (error) {
      console.error('[LoginPage] 登录异常:', error);
      const errMsg = error instanceof Error ? error.message : String(error);
      if (errMsg.includes('Failed to connect') || errMsg.includes('timeout') || errMsg.includes('network')) {
        this.errorMsg = '网络连接失败，请检查网络设置';
      } else if (errMsg.includes('HTTP 401') || errMsg.includes('401')) {
        this.errorMsg = '用户名或密码错误';
      } else if (errMsg.includes('HTTP 400') || errMsg.includes('400')) {
        this.errorMsg = '请求参数错误';
      } else {
        this.errorMsg = errMsg || '登录失败，请重试';
      }
    } finally {
      this.isLoading = false;
    }
  }

  /** 执行注册 */
  async doRegister(): Promise<void> {
    if (!this.validateRegisterForm()) return;
    this.isLoading = true;
    this.errorMsg = '';

    try {
      const data: RegisterRequest = {
        username: this.username.trim(),
        password: this.password,
        email: this.email.trim() || undefined
      };

      const response = await this.authService!.register(data);

      if (response.code === 200) {
        promptAction.showToast({ message: '注册成功，请登录' });
        this.isLoginMode = true;  // 切换到登录模式
        this.password = '';
        this.confirmPassword = '';
      } else {
        this.errorMsg = response.message || '注册失败，请稍后重试';
      }
    } catch (error) {
      console.error('[LoginPage] 注册异常:', error);
      const errMsg = error instanceof Error ? error.message : String(error);
      if (errMsg.includes('Failed to connect') || errMsg.includes('timeout') || errMsg.includes('network')) {
        this.errorMsg = '网络连接失败，请检查网络设置';
      } else if (errMsg.includes('HTTP 409') || errMsg.includes('409')) {
        this.errorMsg = '用户名已存在';
      } else if (errMsg.includes('HTTP 400') || errMsg.includes('400')) {
        this.errorMsg = '请求参数错误';
      } else {
        this.errorMsg = errMsg || '注册失败，请重试';
      }
    } finally {
      this.isLoading = false;
    }
  }

  // ===================== 表单验证 =====================

  private validateForm(): boolean {
    if (!this.username.trim()) {
      this.errorMsg = '请输入用户名';
      return false;
    }
    if (this.username.length < 3) {
      this.errorMsg = '用户名至少3个字符';
      return false;
    }
    if (!this.password) {
      this.errorMsg = '请输入密码';
      return false;
    }
    if (this.password.length < 6) {
      this.errorMsg = '密码至少6位字符';
      return false;
    }
    return true;
  }

  private validateRegisterForm(): boolean {
    if (!this.validateForm()) return false;

    if (this.password !== this.confirmPassword) {
      this.errorMsg = '两次输入的密码不一致';
      return false;
    }
    if (this.email && !this.isValidEmail(this.email)) {
      this.errorMsg = '邮箱格式不正确';
      return false;
    }
    return true;
  }

  private isValidEmail(email: string): boolean {
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return emailRegex.test(email);
  }

  build() {
    Column({ space: 20 }) {
      // Logo / 标题区域
      Column({ space: 10 }) {
        Text("🧠")
          .fontSize(60);

        Text(this.isLoginMode ? "抑郁检测系统" : "创建账户")
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor('#2E7DFF');

        Text(this.isLoginMode ? "登录以开始评估" : "填写信息完成注册")
          .fontSize(15)
          .fontColor('#999');
      }.margin({ top: 40, bottom: 20 });

      // 错误提示
      if (this.errorMsg) {
        Text(this.errorMsg)
          .fontSize(14)
          .fontColor('#E53935')
          .backgroundColor('#FFEBEE')
          .width('85%')
          .padding(10)
          .borderRadius(8)
          .textAlign(TextAlign.Center);
      }

      // 用户名输入
      TextInput({
        placeholder: '请输入用户名',
        text: this.username
      })
        .width('85%')
        .height(50)
        .fontSize(16)
        .backgroundColor('#F5F5F5')
        .borderRadius(25)
        .padding({ left: 20 })
        .onChange((val: string) => {
          this.username = val;
        });

      // 密码输入
      TextInput({
        placeholder: '请输入密码',
        text: this.password
      })
        .type(InputType.Password)
        .width('85%')
        .height(50)
        .fontSize(16)
        .backgroundColor('#F5F5F5')
        .borderRadius(25)
        .padding({ left: 20 })
        .margin({ top: 8 })
        .onChange((val: string) => {
          this.password = val;
        });

      // 确认密码（仅注册模式）
      if (!this.isLoginMode) {
        TextInput({
          placeholder: '确认密码',
          text: this.confirmPassword
        })
          .type(InputType.Password)
          .width('85%')
          .height(50)
          .fontSize(16)
          .backgroundColor('#F5F5F5')
          .borderRadius(25)
          .padding({ left: 20 })
          .margin({ top: 8 })
          .onChange((val: string) => { this.confirmPassword = val; });

        // 邮箱输入（可选）
        TextInput({
          placeholder: '邮箱（可选）',
          text: this.email
        })
          .type(InputType.Normal)
          .width('85%')
          .height(50)
          .fontSize(16)
          .backgroundColor('#F5F5F5')
          .borderRadius(25)
          .padding({ left: 20 })
          .margin({ top: 8 })
          .onChange((val: string) => { this.email = val; });
      }

      // 提交按钮
      Button(this.isLoading ? '处理中...' : (this.isLoginMode ? '登 录' : '注 册'))
        .width('85%')
        .height(48)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .backgroundColor('#2E7DFF')
        .enabled(!this.isLoading)
        .borderRadius(24)
        .margin({ top: 15 })
        .onClick(async () => {
          if (this.isLoginMode) {
            await this.doLogin();
          } else {
            await this.doRegister();
          }
        });

      // 模式切换文字
      Row() {
        Text(this.isLoginMode ? "还没有账号？ " : "已有账号？ ")
          .fontSize(14)
          .fontColor('#666');

        Text(this.isLoginMode ? "立即注册" : "返回登录")
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor('#2E7DFF')
          .onClick(() => this.toggleMode());
      }.margin({ top: 15 })

      // 底部说明
      Text("本应用仅供心理健康参考\n不构成医学诊断依据")
        .fontSize(12)
        .fontColor('#BBB')
        .textAlign(TextAlign.Center)
        .lineHeight(18)
        .margin({ top: 30 });
    }
    .width('100%').height('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor("#fff");
  }
}
