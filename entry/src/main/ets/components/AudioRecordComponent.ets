import picker from '@ohos.file.picker';
import promptAction from '@ohos.promptAction';
import fileIo from '@ohos.file.fs';
import { media } from '@kit.MediaKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { FileUploadUtil } from '../utils/FileUploadUtil';
import { PermissionUtil } from '../utils/PermissionUtil';

@Component
export struct AudioRecordComponent {

  @Prop baseUrl: string = '';
  @Prop showAudioPage: boolean = false;
  @Prop allFinished: boolean = false;

  @State isRecording: boolean = false;
  @State recordingText: string = '🎙️ 开始录音（10秒）';
  @State recordingTime: number = 0;
  @State isUploading: boolean = false;
  @State audioUploaded: boolean = false;

  private mediaRecorder: media.AVRecorder | null = null;
  private audioFilePath: string = '';
  private audioFd: number = -1;
  private recordingTimer: number = -1;

  private context: common.Context | null = null;

  onStartEvaluation: () => void = () => {};

  aboutToAppear(): void {
    this.context = getContext(this);
  }

  cleanup(): void {
    this.stopRecordingInternal();
    this.releaseResources();
  }

  async startRecording(): Promise<void> {
    if (this.isRecording) return;
    if (!this.context) return;

    const ok = await PermissionUtil.requestMicrophonePermission(this.context!);
    if (!ok) return;

    try {
      this.audioFilePath = this.context!.filesDir + '/record_' + Date.now() + '.m4a';
      console.log('[AudioRecord] 录音文件路径:', this.audioFilePath);

      this.mediaRecorder = await media.createAVRecorder();

      this.mediaRecorder.on('error', (err: BusinessError) => {
        console.error('[AudioRecord] 录音器错误:', err.code, err.message);
        promptAction.showToast({ message: '录音失败，请重试' });
        this.isRecording = false;
        this.recordingText = '🎙️ 开始录音（10秒）';
        this.releaseResources();
      });

      this.mediaRecorder.on('stateChange', (state: string, reason: media.StateChangeReason) => {
        console.log(`[AudioRecord] 状态变化: ${state}, 原因: ${reason}`);
      });

      let avProfile: media.AVRecorderProfile = {
        audioBitrate: 48000,
        audioChannels: 1,
        audioCodec: media.CodecMimeType.AUDIO_AAC,
        fileFormat: media.ContainerFormatType.CFT_MPEG_4,
        audioSampleRate: 48000,
      };

      const audioFile = fileIo.openSync(
        this.audioFilePath,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE
      );
      this.audioFd = audioFile.fd;
      console.log('[AudioRecord] 文件fd:', this.audioFd);

      let avConfig: media.AVRecorderConfig = {
        audioSourceType: media.AudioSourceType.AUDIO_SOURCE_TYPE_MIC,
        profile: avProfile,
        url: 'fd://' + this.audioFd,
      };

      await this.mediaRecorder.prepare(avConfig);
      console.log('[AudioRecord] prepare完成, 状态:', this.mediaRecorder.state);

      await this.mediaRecorder.start();
      console.log('[AudioRecord] start调用完成, 当前状态:', this.mediaRecorder.state);

      if (this.mediaRecorder.state !== 'started') {
        throw new Error(`start后状态异常: ${this.mediaRecorder.state}，期望started`);
      }

      this.isRecording = true;
      this.recordingText = '⏹️ 停止录音';
      this.recordingTime = 0;
      promptAction.showToast({ message: '开始录音，10秒后自动停止' });

      this.recordingTimer = setInterval(() => {
        this.recordingTime++;
        if (this.recordingTime >= 10) {
          this.stopRecording();
        }
      }, 1000);

    } catch (e) {
      console.error('[AudioRecord] 启动异常:', e);
      promptAction.showToast({ message: '无法启动录音，请尝试本地上传' });
      this.isRecording = false;
      this.releaseResources();
    }
  }

  async stopRecording(): Promise<void> {
    console.log('[AudioRecord] === 开始停止录音 ===');
    await this.stopRecordingInternal();
    console.log('[AudioRecord] 录音器已停止，准备上传');

    if (this.audioFilePath && fileIo.accessSync(this.audioFilePath)) {
      const stat = fileIo.statSync(this.audioFilePath);
      console.log(`[AudioRecord] 文件信息 - 大小:${stat.size}bytes, 时长:${this.recordingTime}秒`);

      const MIN_VALID_SIZE = this.recordingTime * 1500;
      if (stat.size < MIN_VALID_SIZE) {
        console.error(`[AudioRecord] ⚠️ 文件可能不完整! ${stat.size} < ${MIN_VALID_SIZE}`);
        promptAction.showToast({
          message: `录音文件异常(${Math.round(stat.size / 1024)}KB)，建议本地上传`,
          duration: 4000
        });
        this.releaseResources();
        return;
      }

      this.isUploading = true;
      promptAction.showToast({ message: `录音完成(${this.recordingTime}秒)，正在上传...` });

      try {
        const response = await FileUploadUtil.uploadAudio(this.audioFilePath, this.baseUrl);
        if (response.code === 200) {
          this.audioUploaded = true;
          promptAction.showToast({ message: '语音分析完成 ✅' });
        } else {
          promptAction.showToast({ message: response.message || '语音分析失败' });
        }
      } catch (e) {
        console.error('[AudioRecord] 上传失败:', e);
        promptAction.showToast({ message: '上传失败，请尝试本地上传' });
      }
      this.isUploading = false;
    } else {
      console.error('[AudioRecord] 录音文件不存在');
      promptAction.showToast({ message: '录音文件丢失，请使用本地上传' });
    }
    this.releaseResources();
  }

  async uploadLocalAudio(): Promise<void> {
    try {
      const docPicker = new picker.DocumentViewPicker();
      const result = await docPicker.select();
      if (!result || result.length === 0) return;

      this.isUploading = true;
      promptAction.showToast({ message: '正在上传分析...' });

      const response = await FileUploadUtil.uploadAudio(result[0], this.baseUrl);

      if (response.code === 200) {
        this.audioUploaded = true;
        promptAction.showToast({ message: '语音分析完成 ✅' });
      } else {
        promptAction.showToast({ message: response.message || '分析失败' });
      }
      this.isUploading = false;
    } catch (e) {
      console.error('[AudioRecord] 本地上传失败:', e);
      this.isUploading = false;
      promptAction.showToast({ message: `上传失败: ${JSON.stringify(e)}` });
    }
  }

  private async stopRecordingInternal(): Promise<void> {
    if (!this.isRecording || !this.mediaRecorder) return;

    if (this.recordingTimer !== -1) {
      clearInterval(this.recordingTimer);
      this.recordingTimer = -1;
    }

    const stateBefore = this.mediaRecorder.state;
    console.log(`[AudioRecord] stopInternal, 状态:${stateBefore}, fd:${this.audioFd}`);

    if (stateBefore === 'started' || stateBefore === 'paused') {
      try {
        await this.mediaRecorder.stop();
        console.log('[AudioRecord] ✅ stop() 成功, 状态:', this.mediaRecorder.state);
      } catch (stopErr) {
        console.warn('[AudioRecord] ⚠️ stop() 异常:', stopErr instanceof Error ? stopErr.message : stopErr);
      }
    }

    this.isRecording = false;
    this.recordingText = '🎙️ 开始录音（10秒）';

    if (this.audioFilePath && fileIo.accessSync(this.audioFilePath)) {
      const stat = fileIo.statSync(this.audioFilePath);
      console.log(`[AudioRecord] stop后文件大小: ${stat.size} bytes`);
    }
  }

  private async releaseResources(): Promise<void> {
    if (this.mediaRecorder) {
      try {
        if (this.mediaRecorder.state !== 'idle' && this.mediaRecorder.state !== 'released') {
          try { await this.mediaRecorder.reset(); } catch (_) {}
        }
        await this.mediaRecorder.release();
        console.log('[AudioRecord] release完成');
      } catch (e) {
        console.warn('[AudioRecord] ⚠️ release异常:', e);
      }
      this.mediaRecorder = null;
    }

    if (this.audioFd !== -1) {
      try {
        await fileIo.close(this.audioFd);
        console.log('[AudioRecord] fd已关闭:', this.audioFd);
      } catch (e) {
        console.warn('[AudioRecord] ⚠️ 关闭fd异常:', e);
      }
      this.audioFd = -1;
    }
  }

  private resetRecordingState(): void {
    if (this.recordingTimer !== -1) {
      clearInterval(this.recordingTimer);
      this.recordingTimer = -1;
    }
    this.releaseResources();
    this.isRecording = false;
    this.recordingText = '🎙️ 开始录音（10秒）';
  }

  build() {
    Column({ space: 15 }) {
      Text("🎤 语音采集")
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333');

      if (this.isRecording || this.audioUploaded) {
        Row() {
          Text(this.isRecording ? `🔴 录音中... ${this.recordingTime}/10秒` : '✅ 语音已采集')
            .fontSize(18)
            .fontColor(this.isRecording ? '#FF4D4F' : '#4CAF50')
            .fontWeight(FontWeight.Bold);
        }.margin(10)
      }

      if (this.isUploading) {
        LoadingProgress().width(40).height(40).color('#1677ff').margin(5);
        Text('正在分析...').fontSize(14).fontColor('#1677ff').margin({ bottom: 5 });
      }

      Button(this.recordingText)
        .width('80%')
        .height(50)
        .backgroundColor(this.isRecording ? '#FF4D4F' : '#1677ff')
        .enabled(!this.isUploading && !this.audioUploaded)
        .onClick(async () => {
          if (this.isRecording) {
            await this.stopRecording();
          } else {
            await this.startRecording();
          }
        });

      Button("🎵 本地上传音频")
        .width('80%')
        .height(50)
        .backgroundColor("#5c6bc0")
        .margin({ top: 8 })
        .enabled(!this.isUploading)
        .onClick(async () => await this.uploadLocalAudio());

      Button("✅ 开始综合评估")
        .width('80%')
        .height(50)
        .backgroundColor("#00c864")
        .margin({ top: 15 })
        .onClick(() => this.onStartEvaluation());
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .width('100%')
    .padding(20);
  }
}
