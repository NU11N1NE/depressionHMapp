/**
 * ===================== 用户认证相关 =====================
 */
export interface LoginRequest {
  username: string;
  password: string;
}

export interface RegisterRequest {
  username: string;
  password: string;
  email?: string;
}
interface UserInfoData {
  user_id: number;
  username: string;
}

interface GeneratedTypeLiteralInterface_1 {
  token: string;
  user_id: number;
  username: string;
  user_info?: UserInfoData;
  message?: string;
}

export interface AuthResponse {
  code: number;
  data: GeneratedTypeLiteralInterface_1;
  message?: string;
}

export interface UserInfo {
  userId: number;
  username: string;
  token: string;
  isLoggedIn: boolean;
}

/**
 * ===================== PHQ-8 文本问卷相关 =====================
 */
export interface ChatMessage {
  type: 'ai' | 'user';
  content: string;
  id: number;
}

export interface Phq8StartData {
  ai_reply: string;
  current_question: string;
  progress: string;
  options?: string[];
}

export interface Phq8StartResponse {
  code: number;
  data: Phq8StartData;
}

export interface Phq8AnswerData {
  is_finished: boolean;
  phq_score: number;
  is_depressed: boolean;
  ai_reply: string;
  progress: string;
  current_question?: string;
}

export interface Phq8AnswerResponse {
  code: number;
  data: Phq8AnswerData;
}
/**
 * ===================== 多模态融合评估相关 =====================
 */
export interface FusionPredictData {
  phq_score: number;
  is_depressed: boolean;
  ai_summary?: string;
}

export interface FusionPredictResponse {
  code: number;
  data: FusionPredictData;
}
/** 兼容两种响应结构的融合评估数据 */
export interface FusionPredictCompatibleData {
  phq_score?: number;
  is_depressed?: boolean;
  ai_summary?: string;
  saved?: boolean;
  record_id?: number;
}

/** 兼容两种响应结构的融合评估响应类型 */
export interface FusionPredictCompatibleResponse {
  code?: number;
  data?: FusionPredictCompatibleData;
  phq_score?: number;
  is_depressed?: boolean;
  ai_summary?: string;
}
/**
 * ===================== 历史记录相关 =====================
 */

/** API返回的原始历史记录数据结构 */
export interface ApiAssessmentRecord {
  id?: number;
  user_id?: number;
  created_at?: string;
  phq_score?: number;
  is_depressed?: boolean;
  modalities_used?: string | string[];
  ai_summary?: string;
  depression_level?: string;
}

export interface AssessmentRecord {
  id?: number;
  user_id?: number;
  timestamp: string;
  phq_score: number;
  is_depressed: boolean;
  has_visual: boolean;
  has_audio: boolean;
  ai_summary?: string;
  depression_level: string;
}

export interface HistoryListPagination {
  current_page: number;
  page_size: number;
  total: number;
  total_pages: number;
  has_next: boolean;
  has_prev: boolean;
}

export interface HistoryListData {
  records: AssessmentRecord[];
  pagination: HistoryListPagination;
}

export interface HistoryListResponse {
  code: number;
  data: HistoryListData;
}

export interface HistoryDetailResponse {
  code: number;
  data: AssessmentRecord;
}

/** PHQ-8 答案提交请求体 */
export interface Phq8AnswerRequest {
  option: string;
  free_text?: string;
}

/** 空请求体（用于不需要参数的POST接口） */
export interface EmptyRequest {}
/** 删除记录响应数据 */
export interface DeleteResponseData {
  success: boolean;
}

/** 重置系统状态响应数据 */
export interface ResetResponseData {
  message: string;
}

/** 错误响应数据 */
export interface ErrorResponseData {
  code?: number;
  message?: string;
  _httpStatus?: number;
}

/**
 * ===================== 文件上传响应 =====================
 */
interface GeneratedTypeLiteralInterface_2 {
  analysis_result?: string;
  status?: string;
}

export interface UploadResponse {
  code: number;
  data?: GeneratedTypeLiteralInterface_2;
  message?: string;
}

/**
 * ===================== 通用API响应包装 =====================
 */
export interface ApiResponse<T> {
  code: number;
  data: T;
  message?: string;
}

/**
 * ===================== 应用状态枚举 =====================
 */
export enum TestStep {
  TEXT = 'text',
  IMAGE = 'image',
  AUDIO = 'audio',
  RESULT = 'result'
}

export enum DepressionLevel {
  NORMAL = '正常',              // 0-4
  MILD = '轻微',                // 5-9
  MODERATE = '中度',            // 10-14
  MODERATELY_SEVERE = '中重度', // 15-19
  SEVERE = '重度'               // ≥20
}

/**
 * ===================== 工具函数 =====================
 */

/** 根据PHQ分数获取抑郁等级 */
export function getDepressionLevel(score: number): DepressionLevel {
  if (score >= 20) return DepressionLevel.SEVERE;
  if (score >= 15) return DepressionLevel.MODERATELY_SEVERE;
  if (score >= 10) return DepressionLevel.MODERATE;
  if (score >= 5) return DepressionLevel.MILD;
  return DepressionLevel.NORMAL;
}

/** 获取抑郁等级对应的颜色 */
export function getDepressionColor(level: DepressionLevel): string {
  switch (level) {
    case DepressionLevel.NORMAL:       return '#4CAF50';
    case DepressionLevel.MILD:         return '#8BC34A';
    case DepressionLevel.MODERATE:     return '#FF9800';
    case DepressionLevel.MODERATELY_SEVERE: return '#FF5722';
    case DepressionLevel.SEVERE:       return '#E53935';
    default:                           return '#9E9E9E';
  }
}
