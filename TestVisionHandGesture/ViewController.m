#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>
#import "ViewController.h"
#import "Tool.h"

@interface ViewController () <AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureFileOutputRecordingDelegate>

@property (nonatomic, strong) AVCaptureSession *captureSession;
//output
@property (strong, nonatomic) AVCaptureVideoDataOutput *videoOutput;
@property (strong, nonatomic) AVCaptureAudioDataOutput *audioOutput;

//writer
@property (strong, nonatomic) AVAssetWriter *assetWriter;
@property (strong, nonatomic) AVAssetWriterInput *videoWriterInput;
@property (strong, nonatomic) AVAssetWriterInput *audioWriterInput;

@property (nonatomic, strong) AVCaptureVideoPreviewLayer *previewLayer;
@property (nonatomic, strong) CALayer *overlayLayer;
@property (nonatomic, assign) NSInteger okCount;
@property (nonatomic, assign) BOOL isVideo; //正在录制
@property (nonatomic, strong) NSDate *startVideoDate; //开始录制时间
@property (nonatomic, strong) NSDate *stopVideoDate; //停止录制时间

@property (nonatomic, strong) AVCaptureMovieFileOutput *movieFileOutput; // 视频录制输出
@property (nonatomic, strong) NSURL *videoOutputURL; // 视频输出文件路径

@property (nonatomic, strong) UILabel *isVideoLabel; // 视频输出文件路径
@property (nonatomic, strong) AVSpeechSynthesizer *speechSynthesizer;

@property (nonatomic, assign) BOOL canWrite; // 视频输出文件路径

@property (nonatomic, strong) NSURL *tempFileURL; // 视频输出文件路径

@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setupCamera];
    
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    
    self.isVideoLabel = [[UILabel alloc] initWithFrame:CGRectMake((self.view.frame.size.width - 140)/2, 90, 140, 40)];
    self.isVideoLabel.text = @"正在录制...";
    self.isVideoLabel.textColor = [UIColor whiteColor];
    self.isVideoLabel.backgroundColor = [UIColor redColor];
    self.isVideoLabel.textAlignment = NSTextAlignmentCenter;
    self.isVideoLabel.hidden = YES;
    [self.view addSubview:self.isVideoLabel];
    
    // 初始化语音合成器
    self.speechSynthesizer = [[AVSpeechSynthesizer alloc] init];
    

}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
}

- (void)setupCamera {
    self.captureSession = [[AVCaptureSession alloc] init];
    self.captureSession.sessionPreset = AVCaptureSessionPresetHigh;
    
    // 设置摄像头输入
    AVCaptureDevice *camera = nil;
    NSArray *devices = [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo];
    for (AVCaptureDevice *device in devices) {
        if (device.position == AVCaptureDevicePositionFront) { // 选择前置摄像头
            camera = device;
            break;
        }
    }
    NSError *error = nil;
    AVCaptureDeviceInput *cameraInput = [[AVCaptureDeviceInput alloc] initWithDevice:camera error:&error];
    if (error) {
        NSLog(@"Failed to set up camera input: %@", error.localizedDescription);
        return;
    }
    if ([self.captureSession canAddInput:cameraInput]) {
        [self.captureSession addInput:cameraInput];
    }
    
    
    //输入音频
    error = nil;
    AVCaptureDevice *captureDevice = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];
    AVCaptureDeviceInput *audioInput = [AVCaptureDeviceInput deviceInputWithDevice:captureDevice error:&error];
    if (audioInput && [self.captureSession canAddInput:audioInput]) {
        [self.captureSession addInput:audioInput];
    }

    
    // 设置摄像头输出
    self.videoOutput = [[AVCaptureVideoDataOutput alloc] init];
    self.videoOutput.alwaysDiscardsLateVideoFrames = YES; //巨坑: 这如果不设置, 前几秒会卡在第一桢! 一定要设置
    [self.videoOutput setSampleBufferDelegate:self queue:dispatch_get_main_queue()];
    if ([self.captureSession canAddOutput:self.videoOutput]) {
        [self.captureSession addOutput:self.videoOutput];
    }
    
    // 设置音频输出
    self.audioOutput = [[AVCaptureAudioDataOutput alloc] init];
    [self.audioOutput setSampleBufferDelegate:self queue:dispatch_get_main_queue()];
    [self.captureSession addOutput:self.audioOutput];

    //设置writer
    [self setupAssetWriter];

    // 输出视频
    // 初始化 AVCaptureMovieFileOutput
//    self.movieFileOutput = [[AVCaptureMovieFileOutput alloc] init];
//
//    //捕获会话中特定捕获输入对象和捕获输出对象之间的连接
//        AVCaptureConnection *captureConnection = [self.movieFileOutput connectionWithMediaType:AVMediaTypeVideo];
//
//        //设置防抖
//        if ([captureConnection isVideoStabilizationSupported]) {
//            captureConnection.preferredVideoStabilizationMode = AVCaptureVideoStabilizationModeAuto;
//        }
//
//        //预览图层和视频方向保持一致
//        captureConnection.videoOrientation = [self.previewLayer connection].videoOrientation;
//
//    if ([self.captureSession canAddOutput:self.movieFileOutput]) {
//        [self.captureSession addOutput:self.movieFileOutput];
//    }

    // 设置视频预览层
    self.previewLayer = [[AVCaptureVideoPreviewLayer alloc] initWithSession:self.captureSession];
    self.previewLayer.frame = self.view.bounds;
    self.previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [self.view.layer addSublayer:self.previewLayer];
    
    // 添加一个覆盖层用于绘制关键点
    self.overlayLayer = [CALayer layer];
    self.overlayLayer.frame = self.view.bounds;
    [self.view.layer addSublayer:self.overlayLayer];
    
    // 启动摄像头会话
//    [self.captureSession startRunning];
    // 开始捕获
//    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
//        [self.captureSession startRunning];
        [self.captureSession startRunning];
//        [self.assetWriter startWriting];
//        [self.assetWriter startSessionAtSourceTime:kCMTimeZero];
//    });
}

#pragma mark - AVCaptureVideoDataOutputSampleBufferDelegate

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    if (output == self.videoOutput) {
        BOOL isOk = [self isOkGesture:output didOutputSampleBuffer:sampleBuffer fromConnection:connection];
        if (isOk) {
            //是ok手势
            if (_isVideo) {
                NSTimeInterval timeDifference = [[NSDate date] timeIntervalSinceDate:self.startVideoDate];
                if (timeDifference > 5) {
                    //录制超过5s 此时看到ok手势 要停止video
                    _isVideo = NO;
                    self.isVideoLabel.hidden = YES;
                    _stopVideoDate = [NSDate date];
                    _okCount = 0;
                    NSLog(@"录制停止++++++++++++++");
                    //                if ([self.movieFileOutput isRecording]) {
                    //                    NSLog(@"录制fuckkkkkkk");
                    //                    [self speakText:@"结束录制"];
                    //                    [self.movieFileOutput stopRecording]; // 录制停止后会触发代理方法
                    //                }
                    [self speakText:@"结束录制"];
                    [self.assetWriter finishWritingWithCompletionHandler:^{
                        NSLog(@"Finished writing");
                        // 保存视频到相册
                        UISaveVideoAtPathToSavedPhotosAlbum([self tempFileURL].path, self, @selector(video:didFinishSavingWithError:contextInfo:), NULL);
                        
                        //重置writer
                        [self setupAssetWriter]; // 重新初始化
                    }];
                }
                
            } else {
                //没有录制
                if (self.stopVideoDate) {
                    NSTimeInterval timeDifference = [[NSDate date] timeIntervalSinceDate:self.stopVideoDate];
                    if (timeDifference <= 5) {
                        //离上次结束时间太短
                        NSLog(@"时间太短");
                        return;
                    }
                }
                _okCount++;
                NSLog(@"录制准确count:%ld", _okCount);
                CGFloat maxOkCount = 15;
                if (_okCount > maxOkCount) {
                    //开始录制 连续15次ok
                    _isVideo = YES;
                    _startVideoDate = [NSDate date];
                    NSLog(@"录制开始++++++++++++++");
                    [self speakText:@"开始录制"];
                    self.isVideoLabel.hidden = NO;
                    
                    //                if (![self.movieFileOutput isRecording]) {
                    //                    self.videoOutputURL = [self tempFileURL]; // 获取临时文件路径
                    //                    NSLog(@"录制目录:%@", self.videoOutputURL);
                    //                    [self.movieFileOutput startRecordingToOutputFileURL:self.videoOutputURL recordingDelegate:self];
                    //                }
                    if (output == self.videoOutput) {
                        [self.assetWriter startWriting];
                        //这两行代码一定要写在这里 不能写CMTimeZero
                        CMTime presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
                        [self.assetWriter startSessionAtSourceTime:presentationTime];
                    }
                    
                }
            }
        } else {
            //不是ok手势
            if (!_isVideo) {
                if (_okCount != 0) {
                    NSLog(@"录制取消");
                }
                _okCount = 0;
            }
        }
    }
    
    if (_isVideo) {
        if (output == self.videoOutput && self.videoWriterInput.isReadyForMoreMediaData) {
            [self.videoWriterInput appendSampleBuffer:sampleBuffer];
        } else if (output == self.audioOutput && self.audioWriterInput.isReadyForMoreMediaData) {
            [self.audioWriterInput appendSampleBuffer:sampleBuffer];
        }
    }

}


- (void)setupAssetWriter {
    NSError *error = nil;
//    NSString *outputFilePath = [NSHomeDirectory() stringByAppendingPathComponent:[@"capture" stringByAppendingPathExtension:@"mp4"]];
//    NSURL *outputFileURL = [NSURL fileURLWithPath:outputFilePath];
    _tempFileURL = nil;
    NSURL *outputFileURL = [self tempFileURL];

    self.assetWriter = [AVAssetWriter assetWriterWithURL:outputFileURL fileType:AVFileTypeMPEG4 error:&error];
//    self.assetWriter = [AVAssetWriter assetWriterWithURL:outputFileURL fileType:AVFileTypeQuickTimeMovie error:&error];
    if (error) {
        NSLog(@"Error: %@", error.localizedDescription);
        return;
    }
    
    // 设置视频输入
    NSDictionary *videoSettings = [self.videoOutput recommendedVideoSettingsForAssetWriterWithOutputFileType:AVFileTypeMPEG4];
    self.videoWriterInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:videoSettings];
    self.videoWriterInput.expectsMediaDataInRealTime = YES;
    if ([self.assetWriter canAddInput:self.videoWriterInput]) {
        [self.assetWriter addInput:self.videoWriterInput];
    }
    
    // 设置音频输入
    NSDictionary *audioSettings = [self.audioOutput recommendedAudioSettingsForAssetWriterWithOutputFileType:AVFileTypeMPEG4];
    self.audioWriterInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:audioSettings];
    self.audioWriterInput.expectsMediaDataInRealTime = YES;
    if ([self.assetWriter canAddInput:self.audioWriterInput]) {
        [self.assetWriter addInput:self.audioWriterInput];
    }
}

//#pragma mark - AVCaptureAudioDataOutputSampleBufferDelegate
//
//- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection; ？？？一样？？？
//}

- (NSURL *)tempFileURL {
    NSString *documentDirectory = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) lastObject];
//    NSString *outputPath = [documentDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"output-%@.mov", [[NSUUID UUID] UUIDString]]];
    NSString *outputPath = nil;
    if (_tempFileURL == nil) {
        outputPath = [documentDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"output-%d.mp4", arc4random_uniform(1000000)]];
        _tempFileURL = [NSURL fileURLWithPath:outputPath];
    } else {
        outputPath = _tempFileURL.path;
    }
    
    NSFileManager *fileManager = [NSFileManager defaultManager];
        if ([fileManager fileExistsAtPath:outputPath]) {
            NSError *error;
            NSDictionary *fileAttributes = [fileManager attributesOfItemAtPath:outputPath error:&error];
            if (!error) {
                NSNumber *fileSize = [fileAttributes objectForKey:NSFileSize];
                NSLog(@"录制文件大小为: %@ bytes", fileSize);
                
                // 获取本地 MP4 文件的路径
                NSString *filePath = outputPath;
                 NSURL *fileURL = [NSURL fileURLWithPath:filePath];
                 
                 // 创建 AVURLAsset 对象
                 AVURLAsset *asset = [AVURLAsset URLAssetWithURL:fileURL options:nil];
                 
                 // 获取时长
                 CMTime duration = asset.duration;
                 float durationInSeconds = CMTimeGetSeconds(duration);
                 
                 NSLog(@"视频时长: %.2f 秒", durationInSeconds);
                
            } else {
                NSLog(@"录制获取文件属性时出错: %@", error);
            }
        } else {
            NSLog(@"录制文件不存在");
        }
    
    return [NSURL fileURLWithPath:outputPath];
}

#pragma mark - AVCaptureFileOutputRecordingDelegate

- (void)captureOutput:(AVCaptureFileOutput *)output didStartRecordingToOutputFileAtURL:(NSURL *)fileURL fromConnections:(NSArray<AVCaptureConnection *> *)connections {
    NSLog(@"录制开始回调：%@", fileURL.absoluteString);

}


- (void)captureOutput:(AVCaptureFileOutput *)output didFinishRecordingToOutputFileAtURL:(NSURL *)outputFileURL fromConnections:(NSArray<AVCaptureConnection *> *)connections error:(NSError *)error {
    if (error) {
        NSLog(@"录制视频失败: %@", error.localizedDescription);
        return;
    }

    // 保存视频到相册
    UISaveVideoAtPathToSavedPhotosAlbum(outputFileURL.path, self, @selector(video:didFinishSavingWithError:contextInfo:), NULL);
}

- (void)video:(NSString *)videoPath didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    if (error) {
        NSLog(@"录制保存视频失败: %@", error.localizedDescription);
    } else {
        NSLog(@"录制视频已成功保存到相册: %@", videoPath);
        [Tool showToast:@"录制视频保存成功"];
    }
}

- (BOOL)isOkGesture:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    // 获取视频帧
    CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pixelBuffer) {
        NSLog(@"NOOOOOO pix");
        return NO;
    } else {
        NSLog(@"video pix");
    }
    
    // 创建 Vision 请求
    VNDetectHumanHandPoseRequest *request = [[VNDetectHumanHandPoseRequest alloc] init];
    request.maximumHandCount = 1; // 支持检测多只手
    
    // 创建请求处理器
    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pixelBuffer options:@{}];
    
    NSError *error = nil;
    [handler performRequests:@[request] error:&error];
    
    if (error) {
        NSLog(@"Failed to perform hand pose detection: %@", error.localizedDescription);
        return NO;
    }
    
    // 清除之前的关键点图层
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.overlayLayer.sublayers makeObjectsPerformSelector:@selector(removeFromSuperlayer)];
    });
    
    // 处理检测结果
    NSArray<VNHumanHandPoseObservation *> *results = request.results;
    for (VNHumanHandPoseObservation *handObservation in results) {
        // 遍历所有关键点
        NSArray *allKeys = @[
            VNHumanHandPoseObservationJointNameThumbTip,
            VNHumanHandPoseObservationJointNameThumbCMC,
            VNHumanHandPoseObservationJointNameThumbMP,
            VNHumanHandPoseObservationJointNameThumbIP,

            VNHumanHandPoseObservationJointNameIndexTip,
            VNHumanHandPoseObservationJointNameMiddleTip,
            VNHumanHandPoseObservationJointNameRingTip,
            VNHumanHandPoseObservationJointNameLittleTip,
//            VNHumanHandPoseObservationJointNameWrist
        ];
        
        CGPoint thumbTip = [self pointInHand:VNHumanHandPoseObservationJointNameThumbTip handObservation:handObservation];
        CGPoint thumbIP = [self pointInHand:VNHumanHandPoseObservationJointNameThumbIP handObservation:handObservation];
        CGPoint thumbMP = [self pointInHand:VNHumanHandPoseObservationJointNameThumbMP handObservation:handObservation];
        CGPoint thumbCMC = [self pointInHand:VNHumanHandPoseObservationJointNameThumbCMC handObservation:handObservation];

        CGPoint indexTip = [self pointInHand:VNHumanHandPoseObservationJointNameIndexTip handObservation:handObservation];
        CGPoint middleTip = [self pointInHand:VNHumanHandPoseObservationJointNameMiddleTip handObservation:handObservation];
        CGPoint ringTip = [self pointInHand:VNHumanHandPoseObservationJointNameRingTip handObservation:handObservation];
        CGPoint littleTip = [self pointInHand:VNHumanHandPoseObservationJointNameLittleTip handObservation:handObservation];
        if (middleTip.y < thumbTip.y && ringTip.y < thumbTip.y && littleTip.y < thumbTip.y) {
        } else {
            NSLog(@"三指在下方 NO");
            break;
        }
        
//        BOOL isLine = arePointsAlmostCollinear(thumbTip, thumbCMC, thumbMP, thumbIP, 0.2);
        CGFloat thumbAngle = calculateAngle(thumbTip, thumbCMC, thumbMP);
        if (thumbAngle > 160) {
            //检测指尖和拇指之间距离
            CGFloat thumbABDismiss = calculateDistancePoints(thumbTip, thumbIP);
//            NSLog(@"thum: %@, %@, %@", NSStringFromCGPoint(thumbTip) , NSStringFromCGPoint(thumbIP), NSStringFromCGPoint(thumbMP));
            CGFloat thumbAndIndexDismiss = calculateDistancePoints(thumbTip, indexTip);
            if (thumbAndIndexDismiss <= thumbABDismiss) {
                
                //检测拇指与其他三指距离
                CGFloat thumbAndMiddleDismiss = calculateDistancePoints(thumbTip, middleTip);
                CGFloat thumbAndRingDismiss = calculateDistancePoints(thumbTip, ringTip);
                CGFloat thumbAndLittleDismiss = calculateDistancePoints(thumbTip, littleTip);
//                NSLog(@"三指距离 %lf, %lf, %lf", thumbAndMiddleDismiss, thumbAndRingDismiss, thumbAndLittleDismiss);
                if (thumbAndMiddleDismiss <= thumbAndRingDismiss && thumbAndRingDismiss*0.90 <= thumbAndLittleDismiss) {
                    if (thumbAndMiddleDismiss > thumbAndIndexDismiss * 5) {
                        NSLog(@"三指距离 YES %lf %lf, %lf, %lf", thumbAndMiddleDismiss/thumbAndIndexDismiss, thumbAndMiddleDismiss, thumbAndRingDismiss, thumbAndLittleDismiss);
                        return YES;
                    } else {
                        NSLog(@"三指距离 NO %lf %lf, %lf, %lf", thumbAndMiddleDismiss/thumbAndIndexDismiss, thumbAndMiddleDismiss, thumbAndRingDismiss, thumbAndLittleDismiss);
                    }
                } else {
                    NSLog(@"三指距离 NO %lf, %lf, %lf", thumbAndMiddleDismiss, thumbAndRingDismiss, thumbAndLittleDismiss);
                }

            } else {
                NSLog(@"食指不近:NO");
            }
        } else {
            NSLog(@"line不在一条线:NO line");
        }

//        NSLog(@"isLine: %@, %lf", thumbAngle > 170 ? @"YES" : @"NO", thumbAngle);

        /** 画红点*/
        for (VNHumanHandPoseObservationJointName key in allKeys) {
            NSError *pointError = nil;
            VNRecognizedPoint *point = [handObservation recognizedPointForKey:key error:&pointError];
            if (pointError || !point || point.confidence < 0.5) {
                continue;
            }
            
            // 将关键点坐标从归一化的值转换为屏幕坐o
//            NSLog(@"point location:%lf, %lf", point.location.x, point.location.y);
            
//            CGPoint normalizedPoint = CGPointMake(point.location.x, 1 - point.location.y); // Vision 的坐标系是倒置的
            CGPoint normalizedPoint = CGPointMake(1 - point.location.y, point.location.x); // Vision 的坐标系是倒置的
            CGPoint screenPoint = CGPointMake(normalizedPoint.x * self.view.bounds.size.width,
                                              normalizedPoint.y * self.view.bounds.size.height);
            
            // 在屏幕上绘制红点
            dispatch_async(dispatch_get_main_queue(), ^{
                CALayer *dotLayer = [CALayer layer];
                dotLayer.frame = CGRectMake(screenPoint.x - 5, screenPoint.y - 5, 10, 10);
                dotLayer.backgroundColor = UIColor.redColor.CGColor;
                dotLayer.cornerRadius = 5;
                [self.overlayLayer addSublayer:dotLayer];
            });
        }
        
        //就一个result
        break;
    }
    return NO;
}

- (CGPoint)pointInHand:(VNHumanHandPoseObservationJointName)key handObservation:(VNHumanHandPoseObservation *)handObservation {
    NSError *pointError = nil;
    VNRecognizedPoint *point = [handObservation recognizedPointForKey:key error:&pointError];
    // 将关键点坐标从归一化的值转换为屏幕坐o
//    NSLog(@"point location:%lf, %lf", point.location.x, point.location.y);
    
    CGPoint normalizedPoint = CGPointMake(1 - point.location.y, point.location.x); // Vision 的坐标系是倒置的
    CGPoint screenPoint = CGPointMake(normalizedPoint.x * self.view.bounds.size.width,
                                      normalizedPoint.y * self.view.bounds.size.height);
    return screenPoint;
}

CGFloat calculateDistancePoints(CGPoint p1, CGPoint p2) {
    CGFloat deltaX = p2.x - p1.x;
    CGFloat deltaY = p2.y - p1.y;
    return sqrt(deltaX * deltaX + deltaY * deltaY);
}

BOOL arePointsAlmostCollinear(CGPoint p1, CGPoint p2, CGPoint p3, CGPoint p4, CGFloat tolerance) {
    // 计算斜率
    CGFloat slope12 = (p2.y - p1.y) / (p2.x - p1.x);
    CGFloat slope13 = (p3.y - p1.y) / (p3.x - p1.x);
//    CGFloat slope14 = (p4.y - p1.y) / (p4.x - p1.x);
    
    CGFloat angle = calculateAngle(p1, p2, p3);
    NSLog(@"差值:%lf, 角:%lf, s1:%lf, s2:%lf", fabs(slope12 - slope13), angle, slope12, slope13);
    // 判断斜率是否接近（差值小于 tolerance）
    if (fabs(slope12 - slope13) <= tolerance) {
        return YES;
    }
    return NO;
}

// 计算三个点的夹角
CGFloat calculateAngle(CGPoint p1, CGPoint p2, CGPoint p3) {
    // 计算向量 AB 和 BC
    CGFloat ab_x = p2.x - p1.x;
    CGFloat ab_y = p2.y - p1.y;
    CGFloat bc_x = p3.x - p2.x;
    CGFloat bc_y = p3.y - p2.y;
    
    // 计算点积 AB · BC
    CGFloat dotProduct = (ab_x * bc_x) + (ab_y * bc_y);
    
    // 计算向量模 |AB| 和 |BC|
    CGFloat magnitudeAB = sqrt(ab_x * ab_x + ab_y * ab_y);
    CGFloat magnitudeBC = sqrt(bc_x * bc_x + bc_y * bc_y);
    
    // 防止除以零
    if (magnitudeAB == 0 || magnitudeBC == 0) {
        return 0; // 返回 0 表示无法计算
    }
    
    // 计算余弦值
    CGFloat cosTheta = dotProduct / (magnitudeAB * magnitudeBC);
    
    // 防止浮点精度问题导致 cosTheta 超出 [-1, 1] 范围
    cosTheta = fmin(fmax(cosTheta, -1.0), 1.0);
    
    // 计算夹角（弧度）
    CGFloat angleInRadians = acos(cosTheta);
    
    // 转换为角度
    CGFloat angleInDegrees = angleInRadians * (180.0 / M_PI);
    return angleInDegrees;
}

- (void)speakText:(NSString *)text {
    // 创建语音合成的 Utterance 对象
    AVSpeechUtterance *utterance = [[AVSpeechUtterance alloc] initWithString:text];
    
    // 设置语音语言 (中文: zh-CN, 英文: en-US)
    utterance.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
    
    // 设置语速 (范围: 0.0 - 1.0)
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate; // 或自定义: 0.5
    
    // 设置音调 (范围: 0.5 - 2.0)
    utterance.pitchMultiplier = 1.0;
    
    // 设置语音音量 (范围: 0.0 - 1.0)
    utterance.volume = 1.0;
    
    // 开始语音朗读
    [self.speechSynthesizer speakUtterance:utterance];
}




@end
