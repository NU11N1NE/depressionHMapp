import promptAction from '@ohos.promptAction';
import http from '@ohos.net.http';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { common } from '@kit.AbilityKit';
import { UploadResponse } from '../models/Types';

/**
 * 文件上传工具类
 *
 * 上传流程：
 *   1. fs.open() 打开文件 URI → 获取 fd
 *   2. fs.stat(fd) 获取文件大小
 *   3. fs.read(fd, buffer) 读取文件内容
 *   4. Base64Helper.encodeToString() 编码为 Base64
 *   5. JSON POST 发送到后端 { visual_base64 / audio_base64 }
 */
export class FileUploadUtil {

  /**
   * 核心上传方法 - 读取文件并编码为Base64后JSON上传
   *
   * @param sourceUri    文件 URI（Picker返回或沙箱路径）
   * @param apiUrl       服务端接口地址
   * @param base64Field  JSON字段名（image_base64 / audio_base64）
   * @param maxSizeMB    文件大小限制(MB)
   */
  static async uploadFile(
    sourceUri: string,
    apiUrl: string,
    base64Field: string,
    maxSizeMB: number = 10
  ): Promise<UploadResponse> {

    console.log(`[FileUpload] 开始上传流程`);
    console.log(`[FileUpload] URI: ${sourceUri}`);
    console.log(`[FileUpload] 接口: ${apiUrl}`);
    console.log(`[FileUpload] 字段: ${base64Field}`);

    let req: http.HttpRequest | null = null;
    let file: fs.File | null = null;

    try {
      // 1. 校验URI
      if (!sourceUri || sourceUri.trim() === '') {
        return { code: -1, message: '文件路径不能为空' };
      }

      // 2. 打开文件
      try {
        file = await fs.open(sourceUri, fs.OpenMode.READ_ONLY);
        console.log('[FileUpload] 文件打开成功, fd:', file.fd);
      } catch (error) {
        console.error('[FileUpload] 文件打开失败:', error);
        return { code: -2, message: '无法打开文件，请检查权限' };
      }

      // 3. 获取文件信息
      const stat: fs.Stat = await fs.stat(file.fd);
      console.log(`[FileUpload] 文件大小: ${stat.size} bytes`);

      if (stat.size === 0) {
        return { code: -3, message: '文件内容为空' };
      }
      if (stat.size > maxSizeMB * 1024 * 1024) {
        return { code: -4, message: `文件不能超过${maxSizeMB}MB` };
      }

      // 4. 读取文件内容
      const buffer = new ArrayBuffer(stat.size);
      const readLen: number = await fs.read(file.fd, buffer);
      console.log('[FileUpload] 读取完成, 字节数:', readLen);

      if (readLen === 0) {
        return { code: -5, message: '读取失败：文件为空' };
      }

      // 5. Base64编码
      const uint8Array = new Uint8Array(buffer.slice(0, readLen));
      const base64Helper = new util.Base64Helper();
      const fileBase64 = await base64Helper.encodeToString(uint8Array);
      console.log('[FileUpload] Base64编码完成, 长度:', fileBase64.length);
      // 6. 构建JSON请求体（使用动态字段名）
      const bodyData: Record<string, string> = {};
      bodyData[base64Field] = fileBase64;
      if (base64Field === 'image_base64') {
        bodyData['visual'] = fileBase64;
      }
      const jsonData = JSON.stringify(bodyData);
      console.log('[FileUpload] JSON请求体长度:', jsonData.length);
      console.log(`[FileUpload] 请求体字段: ${Object.keys(bodyData).join(', ')}, base64数据前50字符: ${fileBase64.substring(0, 50)}...`);

      // 7. 发送HTTP请求
      req = http.createHttp();
      const opt: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json'
        },
        extraData: jsonData,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 30000,
        readTimeout: 60000
      };

      console.log('[FileUpload] 发送请求...');
      const res = await req.request(apiUrl, opt);
      console.log('[FileUpload] 响应状态码:', res.responseCode);
      console.log('[FileUpload] 响应内容:', res.result);
      if (res.responseCode === 200) {
        return { code: 200, data: { analysis_result: String(res.result) }, message: '上传成功' };
      } else {
        return { code: res.responseCode, message: `上传失败: ${res.responseCode}` };
      }

    } catch (error) {
      console.error('[FileUpload] 上传异常:', error);
      return { code: -99, message: `上传失败: ${JSON.stringify(error)}` };
    } finally {
      // 关闭文件
      if (file) {
        try {
          await fs.close(file);
          console.log('[FileUpload] 文件已关闭');
        } catch (e) {}
      }
      // 销毁HTTP请求
      if (req) {
        req.destroy();
      }
    }
  }

  /** 上传图片到 /visual/analyze 接口 */
  static async uploadImage(sourceUri: string, baseUrl: string): Promise<UploadResponse> {
    return FileUploadUtil.uploadFile(
      sourceUri,
      baseUrl + '/visual/analyze',
      'image_base64',
      5
    );
  }

  /** 上传音频到 /audio/analyze 接口 */
  static async uploadAudio(sourceUri: string, baseUrl: string): Promise<UploadResponse> {
    return FileUploadUtil.uploadFile(
      sourceUri,
      baseUrl + '/audio/analyze',
      'audio_base64',
      10  // 音频限制10MB
    );
  }

  static getFileExtension(uri: string): string {
    return uri.split('.').pop()?.toLowerCase() || '';
  }
}
