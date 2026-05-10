import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';

/** 批量权限申请的返回结果 */
export interface PermissionBatchResult {
  storage: boolean;
  microphone: boolean;
  camera: boolean;
}

/**
 * 权限管理工具类
 * 统一处理鸿蒙系统权限申请逻辑
 * 参考：鸿蒙官方权限申请最佳实践
 */
export class PermissionUtil {

  /**
   * 申请存储相关权限（读取/写入媒体、音频）
   */
  static async requestStoragePermission(context: common.Context): Promise<boolean> {
    if (!context) {
      console.error('[PermissionUtil] Context为空');
      return false;
    }

    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = [
        "ohos.permission.READ_MEDIA",
        "ohos.permission.WRITE_MEDIA",
        "ohos.permission.READ_MEDIA_AUDIO"
      ] as Permissions[];

      console.log('[PermissionUtil] 开始申请存储权限:', JSON.stringify(permissions));

      // 拉起弹框请求用户授权（官方推荐写法）
      const grantStatus = await atManager.requestPermissionsFromUser(context, permissions);

      console.log('[PermissionUtil] 存储权限申请结果:', JSON.stringify(grantStatus));

      // 获取请求权限的结果（使用 authResults 判断是否全部授权）
      const isAuth = grantStatus.authResults.every(
        (v: number): boolean => v === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );

      if (!isAuth) {
        promptAction.showToast({ message: '请授予存储权限以使用完整功能' });
        return false;
      }

      console.log('[PermissionUtil] 存储权限已全部授予');
      return true;
    } catch (error) {
      console.error('[PermissionUtil] 存储权限申请异常:', error);
      promptAction.showToast({ message: '存储权限申请失败，请在设置中手动开启' });
      return false;
    }
  }

  /**
   * 申请麦克风录音权限
   */
  static async requestMicrophonePermission(context: common.Context): Promise<boolean> {
    if (!context) {
      console.error('[PermissionUtil] Context为空');
      return false;
    }

    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = ["ohos.permission.MICROPHONE"] as Permissions[];

      console.log('[PermissionUtil] 开始申请麦克风权限');

      const grantStatus = await atManager.requestPermissionsFromUser(context, permissions);
      console.log('[PermissionUtil] 麦克风权限申请结果:', JSON.stringify(grantStatus));

      const isAuth = grantStatus.authResults.every(
        (v: number): boolean => v === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );

      if (!isAuth) {
        promptAction.showToast({ message: '请授予麦克风权限以使用录音功能' });
        return false;
      }

      console.log('[PermissionUtil] 麦克风权限已授予');
      return true;
    } catch (error) {
      console.error('[PermissionUtil] 麦克风权限申请异常:', error);
      promptAction.showToast({ message: '麦克风权限申请失败' });
      return false;
    }
  }

  /**
   * 申请相机拍照权限
   */
  static async requestCameraPermission(context: common.Context): Promise<boolean> {
    if (!context) {
      console.error('[PermissionUtil] Context为空');
      return false;
    }

    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = ["ohos.permission.CAMERA"] as Permissions[];

      console.log('[PermissionUtil] 开始申请相机权限');

      const grantStatus = await atManager.requestPermissionsFromUser(context, permissions);
      console.log('[PermissionUtil] 相机权限申请结果:', JSON.stringify(grantStatus));

      const isAuth = grantStatus.authResults.every(
        (v: number): boolean => v === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );

      if (!isAuth) {
        promptAction.showToast({ message: '请授予相机权限以使用拍摄功能' });
        return false;
      }

      console.log('[PermissionUtil] 相机权限已授予');
      return true;
    } catch (error) {
      console.error('[PermissionUtil] 相机权限申请异常:', error);
      promptAction.showToast({ message: '相机权限申请失败' });
      return false;
    }
  }

  /**
   * 批量申请所有所需权限
   */
  static async requestAllPermissions(context: common.Context): Promise<PermissionBatchResult> {
    const p1 = PermissionUtil.requestStoragePermission(context).catch((): boolean => false);
    const p2 = PermissionUtil.requestMicrophonePermission(context).catch((): boolean => false);
    const p3 = PermissionUtil.requestCameraPermission(context).catch((): boolean => false);

    const results = await Promise.all([p1, p2, p3]);

    const batchResult: PermissionBatchResult = {
      storage: results[0],
      microphone: results[1],
      camera: results[2]
    };

    return batchResult;
  }
}
