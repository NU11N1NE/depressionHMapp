
import { ApiService } from './ApiService';
import { AssessmentRecord, HistoryListResponse, HistoryListData, ApiAssessmentRecord } from '../models/Types';
import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';

/**
 * 历史记录管理服务
 * 负责评估记录的增删查、本地缓存与同步
 */
export class HistoryService {
  private api: ApiService;
  private context: common.Context | null = null;
  private localCache: AssessmentRecord[] = [];

  /** Preferences存储键名 */
  private static readonly PREF_NAME = 'depression_app_history';
  private static readonly KEY_CACHE = 'history_cache';

  constructor(api: ApiService) {
    this.api = api;
  }

  /**
   * 初始化（在应用启动时调用）
   */
  async init(context: common.Context): Promise<void> {
    this.context = context;
    await this.loadLocalCache();
  }

  // ===================== 远程数据操作 =====================

  /**
   * 从服务器获取完整历史列表
   */
  async fetchHistoryList(page: number = 1, pageSize: number = 20): Promise<AssessmentRecord[]> {
    try {
      const response = await this.api.getAssessmentHistory(page, pageSize);
      if (response.code === 200 && response.data) {
        const historyData = response.data as HistoryListData;
        const rawRecords: ApiAssessmentRecord[] = historyData.records || [];
        const mapped: AssessmentRecord[] = rawRecords.map((r: ApiAssessmentRecord): AssessmentRecord => ({
          id: r.id,
          user_id: r.user_id || 0,
          timestamp: r.created_at || new Date().toISOString(),
          phq_score: Number(r.phq_score) || 0,
          is_depressed: Boolean(r.is_depressed),
          has_visual: this.parseModalities(r.modalities_used).includes('visual'),
          has_audio: this.parseModalities(r.modalities_used).includes('audio'),
          ai_summary: r.ai_summary || '',
          depression_level: r.depression_level || '未知'
        }));
        console.log(`[HistoryService] 获取到 ${mapped.length} 条记录`);
        this.localCache = mapped;
        await this.saveLocalCache(mapped);
        return mapped;
      }
      return [];
    } catch (error) {
      console.error('[HistoryService] 获取远程历史失败:', error);
      promptAction.showToast({ message: '获取历史记录失败，请检查网络' });
      return this.localCache; // 返回本地缓存作为降级
    }
  }

  /**
   * 删除单条历史记录
   */
  async deleteRecord(recordId: number): Promise<boolean> {
    try {
      const response = await this.api.deleteAssessmentRecord(recordId);
      if (response.code === 200) {
        // 更新本地缓存
        this.localCache = this.localCache.filter(r => r.id !== recordId);
        await this.saveLocalCache(this.localCache);
        console.log('[HistoryService] 记录删除成功, id:', recordId);
        return true;
      }
      return false;
    } catch (error) {
      console.error('[HistoryService] 删除记录失败:', error);
      promptAction.showToast({ message: '删除失败，请重试' });
      return false;
    }
  }

  // ===================== 本地缓存操作 =====================

  /**
   * 保存新的评估记录到本地（评估完成后立即保存）
   */
  async saveRecordLocally(record: AssessmentRecord): Promise<void> {
    this.localCache.unshift(record); // 新记录放在最前面
    await this.saveLocalCache(this.localCache);
    console.log('[HistoryService] 记录已保存到本地, score:', record.phq_score);
  }

  /**
   * 获取本地缓存的记录（离线时使用）
   */
  getLocalCache(): AssessmentRecord[] {
    return [...this.localCache];
  }

  /**
   * 获取本地缓存数量
   */
  getLocalCount(): number {
    return this.localCache.length;
  }

  /**
   * 清空所有本地记录
   */
  async clearAllRecords(): Promise<void> {
    this.localCache = [];
    if (this.context) {
      try {
        const pref = await preferences.getPreferences(this.context, HistoryService.PREF_NAME);
        await pref.clear();
        await pref.flush();
      } catch (e) {
        console.error('[HistoryService] 清除本地记录失败:', e);
      }
    }
  }

  /**
   * 按时间范围筛选记录
   */
  filterByDateRange(startDate: string, endDate: string): AssessmentRecord[] {
    const start = new Date(startDate).getTime();
    const end = new Date(endDate).getTime();

    return this.localCache.filter(r => {
      const ts = new Date(r.timestamp).getTime();
      return ts >= start && ts <= end;
    });
  }

  // ===================== 私有方法 =====================
  /**
   * 解析后端返回的 modalities_used 字段
   */
  private parseModalities(modalities: string | string[] | undefined): string[] {
    if (!modalities) return [];
    if (typeof modalities === 'string') {
      try {
        return JSON.parse(modalities) as string[];
      } catch (_) {
        return modalities.split(',').map(s => s.trim());
      }
    }
    if (Array.isArray(modalities)) {
      return modalities.map(m => String(m));
    }
    return [];
  }

  /**
   * 保存本地缓存到Preferences
   */
  private async saveLocalCache(records: AssessmentRecord[]): Promise<void> {
    if (!this.context) return;

    try {
      const pref = await preferences.getPreferences(this.context, HistoryService.PREF_NAME);
      await pref.put(HistoryService.KEY_CACHE, JSON.stringify(records));
      await pref.flush();
    } catch (e) {
      console.error('[HistoryService] 保存本地缓存失败:', e);
    }
  }

  /**
   * 从Preferences加载本地缓存
   */
  private async loadLocalCache(): Promise<void> {
    if (!this.context) return;

    try {
      const pref = await preferences.getPreferences(this.context, HistoryService.PREF_NAME);
      const cacheStr = await pref.get(HistoryService.KEY_CACHE, '') as string;

      if (cacheStr && cacheStr.length > 0) {
        this.localCache = JSON.parse(cacheStr) as AssessmentRecord[];
        console.log(`[HistoryService] 本地缓存加载完成, 共${this.localCache.length}条记录`);
      }
    } catch (e) {
      console.error('[HistoryService] 加载本地缓存失败:', e);
      this.localCache = [];
    }
  }
}
