import http from '@ohos.net.http';
import {
  LoginRequest,
  RegisterRequest,
  AuthResponse,
  Phq8StartResponse,
  Phq8AnswerResponse,
  FusionPredictResponse,
  HistoryListResponse,
  HistoryDetailResponse,
  ApiResponse,
  Phq8AnswerRequest,
  EmptyRequest,
  DeleteResponseData,
  ResetResponseData,
  ErrorResponseData
} from '../models/Types';

/**
 * HTTP API 服务类
 * 统一管理所有后端API请求
 */
export class ApiService {

  private baseUrl: string;
  private token: string = '';

  constructor(baseUrl: string) {
    this.baseUrl = baseUrl;
  }

  /** 获取基础URL */
  getBaseUrl(): string {
    return this.baseUrl;
  }

  /**
   * 设置认证Token（登录成功后调用）
   */
  setToken(token: string): void {
    this.token = token;
  }

  /** 获取当前Token */
  getToken(): string {
    return this.token;
  }

  /**
   * 构建带认证头的请求选项
   */
  private buildOptions(
    method: http.RequestMethod,
    extraData?: object
  ): http.HttpRequestOptions {
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (this.token) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }
    return {
      method,
      header: headers,
      extraData: extraData !== undefined ? JSON.stringify(extraData) : undefined,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 15000,
      readTimeout: 30000
    };
  }

  // ===================== 用户认证相关 =====================

  /**
   * 用户登录
   */
  async login(data: LoginRequest): Promise<AuthResponse> {
    return this.request<AuthResponse>(http.RequestMethod.POST, '/auth/login', data);
  }

  /**
   * 用户注册
   */
  async register(data: RegisterRequest): Promise<AuthResponse> {
    return this.request<AuthResponse>(http.RequestMethod.POST, '/auth/register', data);
  }

  // ===================== PHQ-8 问卷相关 =====================

  /**
   * 开始PHQ-8测试
   */
  async startPhq8Test(): Promise<Phq8StartResponse> {
    return this.request<Phq8StartResponse>(http.RequestMethod.POST, '/phq8/start', {} as EmptyRequest);
  }

  /**
   * 提交PHQ-8答案
   */
  async submitPhq8Answer(option: string, freeText?: string): Promise<Phq8AnswerResponse> {
    const body: Phq8AnswerRequest = { option, free_text: freeText || '' };
    return this.request<Phq8AnswerResponse>(http.RequestMethod.POST, '/phq8/answer', body);
  }

  // ===================== 多模态评估相关 =====================

  /**
   * 重置后端系统状态（清空上一次评估数据）
   */
  async resetSystemState(): Promise<ApiResponse<ResetResponseData>> {
    return this.request<ApiResponse<ResetResponseData>>(http.RequestMethod.POST, '/reset');
  }

  /**
   * 获取融合评估结果
   */
  async getFusionPrediction(): Promise<FusionPredictResponse> {
    return this.request<FusionPredictResponse>(http.RequestMethod.POST, '/fusion/predict', {} as EmptyRequest);
  }

  // ===================== 历史记录相关 =====================

  /**
   * 获取历史评估记录列表
   */
  async getAssessmentHistory(page: number = 1, pageSize: number = 20): Promise<HistoryListResponse> {
    return this.request<HistoryListResponse>(http.RequestMethod.GET, `/history/list?page=${page}&page_size=${pageSize}`);
  }

  /**
   * 获取单条评估详情
   */
  async getAssessmentDetail(recordId: number): Promise<HistoryDetailResponse> {
    return this.request<HistoryDetailResponse>(http.RequestMethod.GET, `/history/detail/${recordId}`);
  }

  /**
   * 删除历史记录
   */
  async deleteAssessmentRecord(recordId: number): Promise<ApiResponse<DeleteResponseData>> {
    return this.request<ApiResponse<DeleteResponseData>>(http.RequestMethod.DELETE, `/history/delete/${recordId}`);
  }

  // ===================== 通用请求方法 =====================

  /**
   * 通用HTTP请求方法（Promise封装）
   */
  private async request<T>(method: http.RequestMethod, path: string, data?: object): Promise<T> {
    const url = this.baseUrl + path;
    const options = this.buildOptions(method, data);

    console.log(`[ApiService] ${method} ${url}`);

    const req = http.createHttp();
    try {
      const res = await req.request(url, options);
      console.log(`[ApiService] 响应状态码: ${res.responseCode}, 内容:`, res.result?.toString()?.substring(0, 300));
      if (res.responseCode >= 200 && res.responseCode < 300) {
        return JSON.parse(res.result.toString()) as T;
      } else {
        const parsed = JSON.parse(res.result.toString()) as ErrorResponseData;
        console.warn(`[ApiService] 业务错误 ${res.responseCode}:`, JSON.stringify(parsed));
        const errorResponse: ErrorResponseData = {
          code: parsed.code,
          message: parsed.message,
          _httpStatus: res.responseCode
        };
        return errorResponse as T;
      }
    } catch (error) {
      console.error(`[ApiService] 网络请求失败 ${path}:`, error);
      const errMsg = error instanceof Error ? error.message : String(error);
      throw new Error(errMsg);
    } finally {
      req.destroy();
    }
  }
}
