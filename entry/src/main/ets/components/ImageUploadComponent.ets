import picker from '@ohos.file.picker';
import promptAction from '@ohos.promptAction';
import { FileUploadUtil } from '../utils/FileUploadUtil';
import { common } from '@kit.AbilityKit';

/**
 * 图像采集组件
 * 支持相机拍摄和本地上传两种方式
 */
@Component
export struct ImageUploadComponent {

  @Prop baseUrl: string = '';
  @Prop isTextFinished: boolean = false;
  @Prop showImagePage: boolean = false;
  @Prop showAudioPage: boolean = false;

  /** 图片预览URI */
  @State imagePreviewUri: string = '';
  @State isUploading: boolean = false;
  @State uploadStatus: string = '';

  // 自行获取context，不依赖外部传入
  private context: common.Context | null = null;

  onImageUploaded: (success: boolean) => void = () => {};
  onNextStep: () => void = () => {}; // 新增：下一步回调

  aboutToAppear(): void {
    this.context = getContext(this);
  }

  /**
   * 从相册选择图片
   * PhotoViewPicker 内部自带权限管理，无需额外调用 requestPermissionsFromUser
   */
  async pickFromGallery(): Promise<void> {
    if (!this.context) return;

    try {
      const photoPicker = new picker.PhotoViewPicker();
      const opts = new picker.PhotoSelectOptions();
      opts.maxSelectNumber = 1;
      opts.MIMEType = picker.PhotoViewMIMETypes.IMAGE_TYPE; // 只选图片

      const result = await photoPicker.select(opts);
      if (!result || result.photoUris.length === 0) return;

      this.imagePreviewUri = result.photoUris[0];
      await this.doUpload(result.photoUris[0]);
    } catch (e) {
      console.error('[ImageUpload] 选择图片失败:', e);
      promptAction.showToast({ message: `选择失败: ${JSON.stringify(e)}` });
    }
  }

  /**
   * 相机拍摄（预留接口）
   */
  takePhoto(): void {
    // TODO: 使用 @kit.CameraKit 实现实时预览+拍照
    // 当前提示用户使用本地上传
    promptAction.showToast({ message: '拍摄功能开发中，请先使用本地上传' });
  }

  /**
   * 执行上传逻辑
   */
  private async doUpload(uri: string): Promise<void> {
    if (this.isUploading) return;
    this.isUploading = true;
    this.uploadStatus = '正在上传分析...';

    try {
      const response = await FileUploadUtil.uploadImage(uri, this.baseUrl);

      if (response.code === 200) {
        this.uploadStatus = '图像分析完成 ✅';
        promptAction.showToast({ message: '图像分析完成' });
        this.onImageUploaded(true);
      } else {
        this.uploadStatus = '分析失败: ' + (response.message || '未知错误');
        promptAction.showToast({ message: response.message || '图像分析失败' });
        this.onImageUploaded(false);
      }
    } catch (e) {
      console.error('[ImageUpload] 上传异常:', e);
      this.uploadStatus = '上传失败';
      promptAction.showToast({ message: '图像上传失败' });
      this.onImageUploaded(false);
    } finally {
      this.isUploading = false;
    }
  }

  /**
   * 进入下一步（语音阶段）
   */
  goToNextStep(): void {
    this.onNextStep(); // 调用父页面回调
  }

  build() {
    Column({ space: 15 }) {
      Text("📷 表情采集")
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333');

      // 预览区域
      if (this.imagePreviewUri) {
        Image(this.imagePreviewUri)
          .width(200)
          .height(200)
          .objectFit(ImageFit.Cover)
          .borderRadius(12)
          .border({ width: 2, color: '#409DFF', style: BorderStyle.Dashed })
          .margin({ bottom: 5 });

        Text(this.uploadStatus)
          .fontSize(14)
          .fontColor(this.uploadStatus.includes('✅') ? '#4CAF50' : '#666')
          .margin({ bottom: 10 });
      } else {
        Text('请选择或拍摄一张面部表情照片')
          .fontSize(14)
          .fontColor('#999')
          .margin({ bottom: 10 });
      }

      // 上传状态指示
      if (this.isUploading) {
        LoadingProgress()
          .width(40).height(40)
          .color('#1677ff')
          .margin(5);
        Text('上传中...')
          .fontSize(14)
          .fontColor('#1677ff')
      }

      Button("📷 直接拍摄面部")
        .width('80%').height(50)
        .backgroundColor("#1677ff")
        .enabled(!this.isUploading)
        .onClick(() => this.takePhoto());

      Button("🖼️ 本地上传图片")
        .width('80%').height(50)
        .backgroundColor("#5c6bc0")
        .margin({ top: 8 })
        .enabled(!this.isUploading)
        .onClick(async () => await this.pickFromGallery());

      Button("下一步 → 语音")
        .width('80%').height(50)
        .backgroundColor("#00c864")
        .margin({ top: 15 })
        .onClick(() => this.goToNextStep());
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .width('100%')
    .padding(20);
  }
}
