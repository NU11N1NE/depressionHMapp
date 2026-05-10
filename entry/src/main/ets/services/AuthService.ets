import { ApiService } from './ApiService';
import { UserInfo, LoginRequest, RegisterRequest, AuthResponse } from '../models/Types';
import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';

/**
 * 用户认证服务
 * 管理用户登录/注册/登出状态
 */
export class AuthService {
  private api: ApiService;
  private context: common.Context | null = null;
  private currentUser: UserInfo | null = null;

  /** Preferences存储键名 */
  private static readonly PREF_NAME = 'depression_app_auth';
  private static readonly KEY_TOKEN = 'user_token';
  private static readonly KEY_USER_ID = 'user_id';
  private static readonly KEY_USERNAME = 'username';

  constructor(api: ApiService) {
    this.api = api;
  }

  /**
   * 初始化认证服务（在应用启动时调用）
   */
  async init(context: common.Context): Promise<void> {
    this.context = context;
    await this.restoreSession();
  }

  /**
   * 用户登录
   * 适配后端返回格式：data 中可能包含扁平字段 或 嵌套的 user_info 对象
   */
  async login(credentials: LoginRequest): Promise<AuthResponse> {
    const response = await this.api.login(credentials);

    console.log('[AuthService] login() 响应 code:', response.code);
    console.log('[AuthService] login() 响应 data:', JSON.stringify(response.data));

    if (response.code === 200 && response.data) {
      const userData = response.data.user_info || response.data;

      console.log('[AuthService] 解析 userData:', JSON.stringify(userData));
      console.log('[AuthService] 字段检查 - user_id:', userData.user_id, ', username:', userData.username, ', token存在:', !!response.data.token);

      const userInfo: UserInfo = {
        userId: userData.user_id ?? 0,
        username: userData.username || '',
        token: response.data.token,
        isLoggedIn: true
      };

      console.log('[AuthService] 构建 userInfo - userId:', userInfo.userId, ', username:', userInfo.username, ', token长度:', userInfo.token?.length || 0);

      if (!userInfo.userId || !userInfo.username || !userInfo.token) {
        console.error('[AuthService] ⚠️ 登录响应字段不完整，尝试宽松模式设置');
        console.error(`[AuthService]   userId=${userInfo.userId}, username="${userInfo.username}", token长度=${userInfo.token?.length || 0}`);
        // 宽松模式：即使部分字段缺失也设置 currentUser（token 最重要）
        if (userInfo.token) {
          this.currentUser = userInfo;
          this.api.setToken(userInfo.token);
          await this.saveSession(userInfo);
          console.log('[AuthService] ✅ 宽松模式登录成功(部分字段可能为空):', userInfo.username || '(未知)', 'token长度:', userInfo.token.length);
        } else {
          console.error('[AuthService] ❌ Token 为空，无法完成登录');
          return response;
        }
      } else {
        this.currentUser = userInfo;
        this.api.setToken(userInfo.token);
        await this.saveSession(userInfo);
        console.log('[AuthService] ✅ 登录成功:', userInfo.username, '(ID:', userInfo.userId, ')');
      }
    }

    return response;
  }

  /**
   * 用户注册
   */
  async register(data: RegisterRequest): Promise<AuthResponse> {
    return this.api.register(data);
  }

  /**
   * 登出（清除本地会话）
   */
  async logout(): Promise<void> {
    if (this.context) {
      try {
        const pref = await preferences.getPreferences(this.context, AuthService.PREF_NAME);
        await pref.clear();
        await pref.flush();
      } catch (e) {
        console.error('[AuthService] 清除偏好设置失败:', e);
      }
    }
    this.currentUser = null;
    this.api.setToken('');
    console.log('[AuthService] 已登出');
  }

  /**
   * 获取当前登录用户信息
   */
  getCurrentUser(): UserInfo | null {
    return this.currentUser;
  }

  /**
   * 检查是否已登录
   */
  isLoggedIn(): boolean {
    return this.currentUser !== null && this.currentUser.isLoggedIn === true;
  }

  /**
   * 获取当前Token
   */
  getToken(): string {
    return this.currentUser?.token || '';
  }

  // ===================== 本地持久化方法 =====================

  /**
   * 保存登录会话到本地
   */
  private async saveSession(userInfo: UserInfo): Promise<void> {
    if (!this.context) return;

    try {
      const pref = await preferences.getPreferences(this.context, AuthService.PREF_NAME);
      await pref.put(AuthService.KEY_TOKEN, userInfo.token);
      await pref.put(AuthService.KEY_USER_ID, userInfo.userId.toString());
      await pref.put(AuthService.KEY_USERNAME, userInfo.username);
      await pref.flush();
      console.log('[AuthService] 会话已保存到本地');
    } catch (e) {
      console.error('[AuthService] 保存会话失败:', e);
    }
  }

  /**
   * 从本地恢复登录会话（应用启动时自动执行）
   */
  private async restoreSession(): Promise<void> {
    if (!this.context) return;

    try {
      const pref = await preferences.getPreferences(this.context, AuthService.PREF_NAME);
      const token = await pref.get(AuthService.KEY_TOKEN, '') as string;
      const userIdStr = await pref.get(AuthService.KEY_USER_ID, '0') as string;
      const username = await pref.get(AuthService.KEY_USERNAME, '') as string;

      if (token && token.length > 0 && userIdStr !== '0') {
        this.currentUser = {
          userId: parseInt(userIdStr),
          username,
          token,
          isLoggedIn: true
        };
        this.api.setToken(token);
        console.log('[AuthService] 会话恢复成功:', username);
      } else {
        console.log('[AuthService] 无有效本地会话');
      }
    } catch (e) {
      console.error('[AuthService] 恢复会话失败:', e);
    }
  }
}
