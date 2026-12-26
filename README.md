# GestureCam

![Platform](https://img.shields.io/badge/Platform-iOS%2014.0%2B-blue.svg)
![Language](https://img.shields.io/badge/Language-Objective--C-orange.svg)
![Frameworks](https://img.shields.io/badge/Frameworks-AVFoundation%20%7C%20Vision%20%7C%20UIKit-lightgrey.svg)
![Dependencies](https://img.shields.io/badge/Dependencies-Zero%20Third--Party-brightgreen.svg)

一款基于 iOS 原生 **Vision** 与 **AVFoundation** 框架实现的**隔空手势控制录像 App**。  
无需点击屏幕或携带遥控器，面对前置摄像头比出 **👌 OK 手势** 即可自动开始 / 结束视频录制，并伴随语音播报反馈与自动保存到系统相册，适合单人拍摄、健身记录、独行出游等免手动操作场景。

---

### ✨ 功能特点

- 🖐️ **实时手势识别** - 基于 Apple Vision 框架的手部姿态检测
- 👌 **OK 手势控制** - 通过连续 OK 手势触发录制
- 🎥 **高质量录制** - 支持前置摄像头和音频同步录制
- 🔊 **语音反馈** - 录制开始/停止时提供语音提示
- ⚡ **智能防抖** - 5秒冷却期防止误操作
- 💾 **自动保存** - 录制完成后自动保存到相册

## 🎯 应用场景

- 📹 **免提录制** - 双手忙碌时的视频录制
- ♿ **无障碍辅助** - 帮助行动不便的用户控制设备
- 🎓 **教学演示** - 教师上课时自由控制录制
- 🎬 **创意拍摄** - 特殊场景下的远程操控



---

## 核心工作流

```mermaid
graph TD
    A[摄像头捕获视频帧] --> B{手势识别}
    B -->|检测到OK手势| C[okCount++]
    B -->|未检测到手势| D[okCount = 0]
    
    C --> E{okCount > 15?}
    E -->|是| F[开始录制<br/>isVideo = YES]
    E -->|否| G[继续等待]
    
    F --> H[AVAssetWriter startWriting]
    H --> I[添加视频/音频帧到 Writer]
    
    I --> J{检测到OK手势<br/>且已录制>5秒?}
    J -->|是| K[停止录制<br/>isVideo = NO]
    J -->|否| I
    
    K --> L[AVAssetWriter finishWriting]
    L --> M[保存到相册]
    M --> N[重置 Writer]

```

### OK 手势判定逻辑

对检测到的单手关键点（拇指 4 点 + 其余四指指尖）做多维度约束过滤：

1. **姿态朝向过滤**：中指、无名指、小指指尖位于拇指指尖上方，排除倒置或握拳干扰。
2. **拇指形态约束**：计算拇指关键点夹角（`> 160°`），确保拇指处于自然配合构型。
3. **圈形闭合检测**：拇指指尖与食指指尖距离 ≤ 拇指指尖到第一指节（IP）的距离，确认食指与拇指贴合形成“圆圈”。
4. **其余三指张开比例检测**：校验中指、无名指、小指指尖到拇指指尖的距离递增关系，且中指到拇指的距离明显大于拇指与食指间距（`> 5x`），进一步降低与其他手势混淆的概率。

---


## 环境要求

- **开发工具**：Xcode 14.0+
- **系统要求**：iOS 14.0+（`VNDetectHumanHandPoseRequest` 需 iOS 14 及以上）
- **运行设备**：**需要真机运行**

### 快速运行

1. 双击打开 `GestureCam.xcodeproj`。
2. 在 Target `GestureCam` → **Signing & Capabilities** 中选择你自己的 Apple 开发者账号（Team），如有需要修改 Bundle Identifier。
3. 连接 iPhone 真机运行
4. 面对前置摄像头做出并保持 **👌 OK 手势** 约 0.5 秒，听到「开始录制」提示音后即进入录制状态；录制超过 5 秒后再次比出 OK 手势即可结束并自动保存到相册。

### 注意事项
- 需要良好光线，过暗或逆光会影响手部关键点识别。

- 手势需保持约 0.5 秒，且录制 5 秒冷却期内不会响应停止。

- 目前仅支持 OK 手势，后续可扩展更多手势。

- 模拟器无法使用摄像头手势识别，必须真机。


---




