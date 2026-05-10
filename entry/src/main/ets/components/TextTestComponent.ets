import { ChatMessage } from '../models/Types';

/**
 * 文本测试组件
 * 负责PHQ-8问卷的问答交互
 */
@Component
export struct TextTestComponent {

  @Prop messageList: ChatMessage[] = [];
  @Prop progress: string = '0/8';
  @Link userInputText: string;
  @Prop isTextFinished: boolean = false;

  onAnswer: (option: string) => void = () => {};
  onFinish: () => void = () => {};

  build() {
    Column() {
      // 进度显示
      Text(`进度: ${this.progress}`)
        .fontSize(14)
        .fontColor('#666')
        .alignSelf(ItemAlign.End)
        .margin({ right: 10, bottom: 5 });

      Scroll() {
        Column({ space: 10 }) {
          ForEach(this.messageList, (item: ChatMessage) => {
            if (item.type === 'ai') {
              // AI消息（左对齐，灰色背景）
              Row() {
                Text(item.content)
                  .fontSize(15)
                  .lineHeight(22)
                  .textIndent(0)
                  .padding(12)
                  .backgroundColor('#F2F2F2')
                  .borderRadius(12)
                  .width('80%')
              }
              .justifyContent(FlexAlign.Start)
              .width('100%')
            } else {
              // 用户消息（右对齐，蓝色背景）
              Row() {
                Text(item.content)
                  .fontSize(15)
                  .lineHeight(22)
                  .padding(12)
                  .backgroundColor('#D3EAFD')
                  .borderRadius(12)
                  .width('80%')
              }
              .justifyContent(FlexAlign.End)
              .width('100%')
            }
          }, (item: ChatMessage) => item.id.toString());
        }
        .width('100%')
        .padding(10);
      }
      .layoutWeight(1)
      .backgroundColor('#fafafa')
      .scrollable(ScrollDirection.Vertical)
      .edgeEffect(EdgeEffect.Spring);

      // 自由文本输入
      TextInput({ placeholder: '补充你的感受...', text: this.userInputText })
        .width('94%')
        .height(48)
        .border({ width: 1, color: '#ddd', radius: 8 })
        .margin(5)
        .onChange((val: string) => { this.userInputText = val; });

      // 快捷选项按钮
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceAround }) {
        Button('完全没有')
          .width('48%').height(42)
          .fontSize(14)
          .backgroundColor('#E8F5E9')
          .fontColor('#2E7D32')
          .onClick(() => this.onAnswer('完全没有'));

        Button('几天')
          .width('48%').height(42)
          .fontSize(14)
          .backgroundColor('#E3F2FD')
          .fontColor('#1565C0')
          .onClick(() => this.onAnswer('几天'));

        Button('一半以上天数')
          .width('48%').height(42)
          .fontSize(14)
          .margin({ top: 8 })
          .backgroundColor('#FFF3E0')
          .fontColor('#E65100')
          .onClick(() => this.onAnswer('一半以上天数'));

        Button('几乎每天')
          .width('48%').height(42)
          .fontSize(14)
          .margin({ top: 8 })
          .backgroundColor('#FFEBEE')
          .fontColor('#C62828')
          .onClick(() => this.onAnswer('几乎每天'));
      }
      .width('100%').padding(5);
    }
    .width('100%').height('100%');
  }
}
